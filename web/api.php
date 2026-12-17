<?php
/**
 * uhm web API — single endpoint for the panel tabs
 * FILE: api.php
 *
 * Every answer comes from uhmtool.sh, invoked through sudo. The web user
 * never reads or writes a root-owned file directly.
 *
 * Params:
 *   ?g=log&a=tail&pos=N&lines=N   Read the log from a byte offset
 *   ?g=log&a=grep&q=TERM          Search every rotation, .gz included
 *   ?g=log&a=status               uhmd service state
 *   ?g=acl&a=list                 Editable ACL files
 *   ?g=acl&a=read&name=NAME       ACL file content
 *   ?g=acl&a=write&name=NAME&hash=HASH  ACL content (POST); HASH from read
 *   ?g=fw&a=read                  Firewall switches
 *   ?g=fw&a=write&key=KEY&value=V Set one switch on or off (POST)
 *   ?g=report&a=mac&q=MAC         Per-MAC report across local sources
 *   ?g=report&a=grace             Grace period list
 *   ?g=report&a=consistency       Consistency check and totals
 *   ?g=report&a=search&q=QUERY    Search by IP or hostname
 *   ?g=unifi&a=ACTION             UniFi reports
 */

header('Content-Type: application/json');
header('Cache-Control: no-store');

define('UHM_TOOL', '/etc/uhm/tools/uhmtool.sh');
define('MAX_BODY_BYTES', 1048576);

$actions = [
    'log'    => ['tail', 'grep', 'status'],
    'acl'    => ['list', 'read', 'write'],
    'fw'     => ['read', 'write'],
    'report' => ['mac', 'grace', 'consistency', 'search'],
    'unifi'  => ['status', 'authorized', 'vouchers', 'guests', 'unauthorized'],
];

// Every query parameter is read through this: PHP turns ?g[]=x into an array,
// and an array reaching isset($actions[$group]) is a fatal TypeError, not a
// clean JSON error. A non-string parameter becomes '' and falls through the
// same validation as any other bad value.
function get_param(string $name, string $default = ''): string {
    $value = $_GET[$name] ?? null;
    return is_string($value) ? $value : $default;
}

function fail(string $message, int $code = 400): void {
    http_response_code($code);
    echo json_encode(['error' => $message]);
    exit;
}

$group  = get_param('g');
$action = get_param('a');

if (!isset($actions[$group]) || !in_array($action, $actions[$group], true)) {
    fail('unknown action');
}

// Arguments are passed as a separate argv entry each, never interpolated
// into a shell string, so a crafted value cannot reach the shell.
$args = [$group, '--' . $action];
$body = null;

switch ($group . ':' . $action) {
    case 'log:tail':
        $pos   = get_param('pos', '0');
        $lines = get_param('lines', '200');
        if (!ctype_digit($pos))   { $pos = '0'; }
        if (!ctype_digit($lines)) { $lines = '200'; }
        $args[] = $pos;
        $args[] = $lines;
        break;

    case 'log:grep':
    case 'report:mac':
    case 'report:search':
        $query = trim(get_param('q'));
        if ($query === '') {
            fail('empty search term');
        }
        $args[] = $query;
        break;

    case 'acl:read':
        $args[] = get_param('name');
        break;

    case 'acl:write':
        if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
            fail('write requires POST', 405);
        }
        // A page from another origin cannot send this header without a CORS
        // grant, and this API grants none.
        if (($_SERVER['HTTP_X_UHM_ACL_WRITE'] ?? '') !== '1') {
            fail('write header required', 403);
        }
        $body = file_get_contents('php://input', false, null, 0, MAX_BODY_BYTES + 1);
        if ($body === false) {
            fail('cannot read request body');
        }
        if (strlen($body) > MAX_BODY_BYTES) {
            fail('content too large', 413);
        }
        $hash = get_param('hash');
        if (!preg_match('/^[0-9a-f]{64}$/D', $hash)) {
            fail('reload the page before saving');
        }
        $args[] = get_param('name');
        $args[] = $hash;
        break;

    case 'fw:write':
        if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
            fail('write requires POST', 405);
        }
        if (($_SERVER['HTTP_X_UHM_FW_WRITE'] ?? '') !== '1') {
            fail('write header required', 403);
        }
        $key   = get_param('key');
        $value = get_param('value');
        if (!preg_match('/^[A-Z][A-Z0-9_]{0,63}$/', $key) || !in_array($value, ['on', 'off'], true)) {
            fail('invalid switch');
        }
        $args[] = $key;
        $args[] = $value;
        break;
}

$command = array_merge(['sudo', '-n', UHM_TOOL], $args);

// stderr goes to /dev/null: nothing here reads it, and an unread pipe would
// deadlock the request as soon as the child wrote more than its 64 KiB buffer.
$descriptors = [
    0 => ['pipe', 'r'],
    1 => ['pipe', 'w'],
    2 => ['file', '/dev/null', 'w'],
];
$process = proc_open($command, $descriptors, $pipes);
if (!is_resource($process)) {
    fail('cannot run uhmtool.sh', 500);
}

if ($body !== null) {
    fwrite($pipes[0], $body);
}
fclose($pipes[0]);

$stdout = stream_get_contents($pipes[1]);
fclose($pipes[1]);
proc_close($process);

$stdout = trim((string) $stdout);
if ($stdout === '' || json_decode($stdout) === null) {
    fail('uhmtool.sh returned no data', 500);
}

echo $stdout;
