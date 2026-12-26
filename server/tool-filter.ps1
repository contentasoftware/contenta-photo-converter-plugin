# Contenta Photo Converter MCP tool filter for the Claude Code plugin. launch.cmd runs the app's own MCP server
# ("<exe> serve"), or the Node launcher when the app is missing, through this script. Every line passes through
# unchanged in both directions, except that the plugin keeps to the tools below:
#   - an answer to tools/list keeps only these tools; the rest of the answer is left as it is;
#   - a tools/call for any other tool is answered here with an error and never reaches the app.
# Nothing is downloaded, written to disk or sent anywhere.
param(
  [Parameter(Mandatory = $true, Position = 0)][string]$Command,
  [Parameter(ValueFromRemainingArguments = $true)][string[]]$Arguments = @()
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Web.Extensions
$allowed = @('convert_image', 'batch_convert', 'run_job', 'check_image', 'create_pdf_album', 'create_slideshow', 'merge_pdfs', 'detect_format', 'get_file_info', 'list_formats', 'list_effects', 'read_metadata', 'write_metadata', 'get_license_status', 'register_license', 'get_started')
$utf8 = New-Object System.Text.UTF8Encoding $false
[Console]::InputEncoding = $utf8
[Console]::OutputEncoding = $utf8

$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = $Command
$psi.Arguments = (@($Arguments) | ForEach-Object { '"' + $_ + '"' }) -join ' '
$psi.UseShellExecute = $false
$psi.RedirectStandardInput = $true
$psi.RedirectStandardOutput = $true
$psi.StandardOutputEncoding = $utf8
$app = [System.Diagnostics.Process]::Start($psi)

$shared = [hashtable]::Synchronized(@{
  allowed = $allowed; refusal = "is not a tool of the Contenta Photo Converter plugin. The plugin offers only these tools: convert_image, batch_convert, run_job, check_image, create_pdf_album, create_slideshow, merge_pdfs, detect_format, get_file_info, list_formats, list_effects, read_metadata, write_metadata, get_license_status, register_license."
  # JSON-RPC string ids are case-sensitive, unlike keys in a PowerShell @{}.
  listIds = [hashtable]::Synchronized([hashtable]::new([StringComparer]::Ordinal))
  batchErrors = [hashtable]::Synchronized([hashtable]::new([StringComparer]::Ordinal))
  lock = New-Object object
  stdout = [Console]::OpenStandardOutput(); toApp = $app.StandardInput.BaseStream; fromClient = [Console]::In
})

# Client to app, on its own thread: tools/list ids are noted so their answers can be filtered; a tools/call for a
# tool the plugin does not offer is answered here. At the end of input the app's stdin is closed, so it ends.
$clientPump = {
  param($s)
  Add-Type -AssemblyName System.Web.Extensions
  $json = New-Object System.Web.Script.Serialization.JavaScriptSerializer
  $json.MaxJsonLength = [int]::MaxValue
  $json.RecursionLimit = 1000
  $utf8 = New-Object System.Text.UTF8Encoding $false
  function Send($stream, $text) {
    $bytes = $utf8.GetBytes($text + "`n")
    $stream.Write($bytes, 0, $bytes.Length)
    $stream.Flush()
  }
  function ToClient($obj) {
    [System.Threading.Monitor]::Enter($s.lock)
    try { Send $s.stdout ($json.Serialize($obj)) } finally { [System.Threading.Monitor]::Exit($s.lock) }
  }
  # $null to pass the message on, or the error answer (@{} for a notification, which gets no answer).
  function Check($m) {
    if ($m -isnot [System.Collections.Generic.IDictionary[string, object]]) { return $null }
    $hasId = $m.ContainsKey('id') -and $null -ne $m['id']
    if ($m['method'] -eq 'tools/list' -and $hasId) { $s.listIds[$json.Serialize($m['id'])] = $true; return $null }
    if ($m['method'] -ne 'tools/call') { return $null }
    $p = $m['params']
    $name = if ($p -is [System.Collections.Generic.IDictionary[string, object]]) { [string]$p['name'] } else { '' }
    if ($s.allowed -contains $name) { return $null }
    if (-not $hasId) { return @{} }
    return [ordered]@{ jsonrpc = '2.0'; id = $m['id']; error = [ordered]@{ code = -32602; message = "Unknown tool: $name. $name $($s.refusal)" } }
  }
  try {
    while ($null -ne ($line = $s.fromClient.ReadLine())) {
      # Match decoded JSON, since even the slash in a method name may be escaped.
      try { $msg = $json.DeserializeObject($line.TrimStart([char]0xFEFF)) } catch {
        ToClient @{ jsonrpc = '2.0'; id = $null; error = @{ code = -32700; message = 'Cannot parse client message' } }
        continue
      }
      $forward = $line
      if ($msg -is [object[]]) {
        $keep = New-Object System.Collections.Generic.List[object]
        $answers = New-Object System.Collections.Generic.List[object]
        $batchKey = $null
        foreach ($m in $msg) {
          $r = Check $m
          if ($null -eq $r) {
            $keep.Add($m)
            if ($null -eq $batchKey -and $null -ne $m['method'] -and $null -ne $m['id']) {
              $batchKey = $json.Serialize($m['id'])
            }
          } elseif ($r.Count -gt 0) { $answers.Add($r) }
        }
        if ($keep.Count -ne $msg.Count) {
          # A legacy batch gets one reply array. Join refusals to the app's reply
          # using the first forwarded request id, unless only notifications remain.
          if ($answers.Count -gt 0) {
            if ($null -eq $batchKey) { ToClient $answers.ToArray() }
            else { $s.batchErrors[$batchKey] = $answers.ToArray() }
          }
          $forward = if ($keep.Count -gt 0) { $json.Serialize($keep.ToArray()) } else { $null }
        }
      } elseif ($null -ne $msg) {
        $r = Check $msg
        if ($null -ne $r) {
          if ($r.Count -gt 0) { ToClient $r }
          $forward = $null
        }
      }
      if ($null -ne $forward) { Send $s.toApp $forward }
    }
  } catch { }
  try { $s.toApp.Close() } catch { }
}
$runspace = [powershell]::Create()
$null = $runspace.AddScript($clientPump).AddArgument($shared)
$null = $runspace.BeginInvoke()

# App to client, here: an answer to a noted tools/list keeps only the allowed tools; every other line as it came.
$json = New-Object System.Web.Script.Serialization.JavaScriptSerializer
$json.MaxJsonLength = [int]::MaxValue
$json.RecursionLimit = 1000
function FilterAnswer($m) {
  if ($m -isnot [System.Collections.Generic.IDictionary[string, object]] -or $m.ContainsKey('method') -or -not $m.ContainsKey('id')) { return $false }
  $key = $json.Serialize($m['id'])
  if (-not $shared.listIds.ContainsKey($key)) { return $false }
  $shared.listIds.Remove($key)
  $result = $m['result']
  if ($result -isnot [System.Collections.Generic.IDictionary[string, object]] -or $result['tools'] -isnot [object[]]) { return $false }
  $kept = New-Object System.Collections.Generic.List[object]
  foreach ($t in $result['tools']) {
    if ($t -is [System.Collections.Generic.IDictionary[string, object]] -and $allowed -contains [string]$t['name']) { $kept.Add($t) }
  }
  $result['tools'] = $kept.ToArray()
  return $true
}
$fromApp = $app.StandardOutput
while ($null -ne ($line = $fromApp.ReadLine())) {
  $text = $line
  if ($shared.listIds.Count -gt 0 -or $shared.batchErrors.Count -gt 0) {
    try { $msg = $json.DeserializeObject($line) } catch {
      # Never emit an uninspected tool list.
      $msg = @{ jsonrpc = '2.0'; id = $null; error = @{ code = -32700; message = 'Cannot parse app message' } }
      $text = $json.Serialize($msg)
    }
    $changed = $false
    if ($msg -is [object[]]) {
      foreach ($m in $msg) {
        if (FilterAnswer $m) { $changed = $true }
        if ($shared.batchErrors.Count -gt 0 -and $null -ne $m['id'] -and $null -eq $m['method']) {
          $key = $json.Serialize($m['id'])
          if ($shared.batchErrors.ContainsKey($key)) {
            $msg += $shared.batchErrors[$key]
            $shared.batchErrors.Remove($key)
            $changed = $true
          }
        }
      }
    } elseif ($null -ne $msg) { $changed = FilterAnswer $msg }
    if ($changed) { $text = $json.Serialize($msg) }
  }
  $bytes = $utf8.GetBytes($text + "`n")
  [System.Threading.Monitor]::Enter($shared.lock)
  try { $shared.stdout.Write($bytes, 0, $bytes.Length); $shared.stdout.Flush() } finally { [System.Threading.Monitor]::Exit($shared.lock) }
}
$app.WaitForExit()
[Environment]::Exit($app.ExitCode)
