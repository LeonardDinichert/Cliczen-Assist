<#
Cliczen Assistance: NinjaOne script for Windows, run as SYSTEM by NinjaOne, once after installation and then every day.
It links this computer to Cliczen. It downloads nothing and installs nothing: NinjaOne installs the app itself (.exe, /S).

1. Creates a new secret of 32 random bytes from the system's secure generator.
2. Writes its fingerprint (lower-case hex SHA-256) to the NinjaOne custom field, with the local NinjaOne tool.
3. Only then replaces %ProgramData%\Cliczen\enrol.json in one step.
Any failure keeps the previous file and exits non-zero. The secret is never printed nor passed as an argument.

No parameter is needed, so it can be the "Post-script" of the installation. Optional ones, or the matching environment variables:
  -ServerUrl URL       CLICZEN_SERVER_URL        default https://assist.cliczen.ch
  -NodeId N            CLICZEN_NODE_ID           NinjaOne device number; defaults to NINJA_AGENT_NODE_ID
  -Field NAME          CLICZEN_NINJA_FIELD       custom field, default cliczenFingerprint

Written for Windows PowerShell 5.1.
#>
[CmdletBinding()]
param(
  [string]$ServerUrl = $(if ($env:CLICZEN_SERVER_URL) { $env:CLICZEN_SERVER_URL } else { 'https://assist.cliczen.ch' }),
  [string]$NodeId = $(if ($env:CLICZEN_NODE_ID) { $env:CLICZEN_NODE_ID } else { $env:NINJA_AGENT_NODE_ID }),
  [string]$Field = $(if ($env:CLICZEN_NINJA_FIELD) { $env:CLICZEN_NINJA_FIELD } else { 'cliczenFingerprint' })
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 3

function Fail([string]$Message, [int]$Code = 1) {
  [Console]::Error.WriteLine("Cliczen : $Message")
  exit $Code
}
function Say([string]$Message) { Write-Output "Cliczen : $Message" }

# Well-known SIDs, so the script works whatever the language of Windows.
$SID_SYSTEM = 'S-1-5-18'
$SID_ADMINS = 'S-1-5-32-544'
$SID_USERS = 'S-1-5-32-545'
$TRUSTED = @($SID_SYSTEM, $SID_ADMINS, 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464') # last: TrustedInstaller

# ---- checks, before anything changes ----
if ($null -eq $ServerUrl) { $ServerUrl = '' }
if ($null -eq $NodeId) { $NodeId = '' }
# Only characters that need no escaping in JSON, so the address can be written as is.
# \z, not $: $ would let a final line break through.
$ServerUrl = $ServerUrl.Trim()
$NodeId = $NodeId.Trim()
if ($ServerUrl -cnotmatch '^https://[A-Za-z0-9.-]+(/[A-Za-z0-9._~/-]*)?\z') { Fail 'adresse du serveur invalide : une adresse https:// est attendue.' 2 }
$ServerUrl = $ServerUrl.TrimEnd('/')
if ($NodeId -cnotmatch '^[1-9][0-9]{0,15}\z') { Fail 'numéro d''appareil NinjaOne manquant ou invalide.' 2 }
if ($Field -cnotmatch '^[A-Za-z][A-Za-z0-9_]{0,63}\z') { Fail 'nom du champ NinjaOne invalide.' 2 }
$me = [Security.Principal.WindowsIdentity]::GetCurrent()
$isAdmin = (New-Object Security.Principal.WindowsPrincipal $me).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not ($isAdmin -or $me.IsSystem)) { Fail 'ce script doit être lancé par NinjaOne, en tant que SYSTEM.' 2 }

$cli = Join-Path $env:ProgramData 'NinjaRMMAgent\ninjarmm-cli.exe'
if (-not (Test-Path -LiteralPath $cli -PathType Leaf)) { Fail 'l''outil NinjaOne (ninjarmm-cli.exe) est introuvable.' 3 }

$dir = Join-Path $env:ProgramData 'Cliczen'
$dest = Join-Path $dir 'enrol.json'
$tmp = $null

function Test-ReparsePoint($Item) { return [bool]($Item.Attributes -band [IO.FileAttributes]::ReparsePoint) }

# A folder we may use: a real folder (not a link or junction), owned by SYSTEM or the administrators,
# that nobody else may change. A normal user can create folders in ProgramData and would own them.
function Test-Trusted([string]$Path) {
  $item = Get-Item -LiteralPath $Path -Force
  if (-not $item.PSIsContainer -or (Test-ReparsePoint $item)) { return $false }
  $acl = Get-Acl -LiteralPath $Path
  if ($TRUSTED -notcontains $acl.GetOwner([Security.Principal.SecurityIdentifier]).Value) { return $false }
  $changes = [Security.AccessControl.FileSystemRights]'Write, Delete, DeleteSubdirectoriesAndFiles, ChangePermissions, TakeOwnership'
  foreach ($rule in $acl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])) {
    if ($rule.AccessControlType -ne 'Allow') { continue }
    if ($TRUSTED -contains $rule.IdentityReference.Value) { continue }
    if (($rule.FileSystemRights -band $changes) -ne 0) { return $false }
  }
  return $true
}

# Full control for SYSTEM and the administrators, read for users, nothing inherited from ProgramData.
function New-FolderAcl {
  $acl = New-Object Security.AccessControl.DirectorySecurity
  $acl.SetAccessRuleProtection($true, $false)
  $inherit = [Security.AccessControl.InheritanceFlags]'ContainerInherit, ObjectInherit'
  $none = [Security.AccessControl.PropagationFlags]::None
  foreach ($pair in @(@($SID_SYSTEM, 'FullControl'), @($SID_ADMINS, 'FullControl'), @($SID_USERS, 'ReadAndExecute'))) {
    $sid = New-Object Security.Principal.SecurityIdentifier $pair[0]
    $acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule($sid, $pair[1], $inherit, $none, 'Allow')))
  }
  $acl.SetOwner((New-Object Security.Principal.SecurityIdentifier $SID_ADMINS))
  return $acl
}

# Replaces $To with $From in one step. A link at the destination is removed, never followed.
function Set-FileAtomically([string]$From, [string]$To) {
  $old = Get-Item -LiteralPath $To -Force -ErrorAction SilentlyContinue
  if ($null -ne $old) {
    if ($old.PSIsContainer -and -not (Test-ReparsePoint $old)) { throw 'destination is a folder' }
    # Deleting a link or junction removes the link only, not what it points to.
    if (Test-ReparsePoint $old) { if ($old.PSIsContainer) { [IO.Directory]::Delete($To) } else { [IO.File]::Delete($To) } }
  }
  # A plain $null would reach .NET as an empty path and fail: NullString is a real null (no backup copy).
  if ([IO.File]::Exists($To)) { [IO.File]::Replace($From, $To, [NullString]::Value) } else { [IO.File]::Move($From, $To) }
}

try {
  # ---- the folder ----
  if (Test-Path -LiteralPath $dir) {
    if (-not (Test-Trusted $dir)) {
      # Prepared by someone else beforehand: not trusted. Renaming moves the link or folder itself, never what it points to.
      $aside = 'Cliczen.non-fiable-' + (Get-Date -Format 'yyyyMMddHHmmss') + '-' + $PID
      Rename-Item -LiteralPath $dir -NewName $aside
      Say 'un dossier Cliczen préparé par quelqu''un d''autre a été mis de côté.'
    }
  }
  $acl = New-FolderAcl
  if (-not (Test-Path -LiteralPath $dir)) {
    # Created with its rights in one step, so nobody can slip a file in before they apply.
    [void][IO.Directory]::CreateDirectory($dir, $acl)
  } else {
    Set-Acl -LiteralPath $dir -AclObject $acl
  }
  if (-not (Test-Trusted $dir)) { Fail 'le dossier Cliczen n''a pas les bons droits.' 3 }

  # ---- a new secret, its fingerprint in NinjaOne, then the file ----
  $bytes = New-Object byte[] 32
  $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
  try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
  $secret = [Convert]::ToBase64String($bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_')
  if ($secret -cnotmatch '^[A-Za-z0-9_-]{43}$') { Fail 'impossible de créer un secret.' 5 }
  $sha = [Security.Cryptography.SHA256]::Create()
  try { $hash = $sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($secret)) } finally { $sha.Dispose() }
  $fingerprint = -join ($hash | ForEach-Object { $_.ToString('x2') })

  $tmp = Join-Path $dir ('.enrol.' + [Guid]::NewGuid().ToString('N'))
  $json = '{"version":1,"nodeId":' + $NodeId + ',"secret":"' + $secret + '","serverUrl":"' + $ServerUrl + '"}'
  [IO.File]::WriteAllText($tmp, $json, (New-Object Text.UTF8Encoding $false))
  Remove-Variable secret, json, bytes

  # The fingerprint is harmless if read: it can check the secret, not reveal it.
  # Errors on the tool's own output must not stop the script before its exit code is read.
  $ErrorActionPreference = 'Continue'
  & $cli set $Field $fingerprint *> $null
  $code = $LASTEXITCODE
  $ErrorActionPreference = 'Stop'
  if ($code -ne 0) { Fail ('impossible d''écrire l''empreinte dans NinjaOne : l''ancienne inscription est conservée (code ' + $code + ').') 6 }

  try { Set-FileAtomically $tmp $dest } catch { Fail 'impossible de remplacer le fichier d''inscription.' 7 }
  $tmp = $null
  Say 'inscription renouvelée.'
} catch {
  # Only the kind of error and its line: a message could carry a path or a value.
  Fail ('erreur inattendue (' + $_.Exception.GetType().Name + ', ligne ' + $_.InvocationInfo.ScriptLineNumber + ').') 9
} finally {
  if ($tmp -and (Test-Path -LiteralPath $tmp)) { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }
}
exit 0
