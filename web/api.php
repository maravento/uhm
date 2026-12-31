<?php
/**
 * uhm web API — single endpoint for the panel tabs
 * FILE: api.php
 *
 * Log requests read /var/log/uhm.log here, without sudo: the file is
 * root:www-data 640. Every other answer comes from uhmtool.sh, invoked
 * through sudo. The web user never writes a root-owned file directly.
 *
 * Params:
 *   ?g=log&a=tail&pos=N&lines=N&id=ID  Log from a byte offset; ID from tail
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
define('UHM_LOG', '/var/log/uhm.log');
define('MAX_GREP_LINES', 3000);
define('GREP_SECONDS', 20);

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

// Error text in Spanish when the main browser language is Spanish. A message
// without an entry is returned as written.
function error_text(string $message): string {
    if (!preg_match('/^\s*es\b/i', $_SERVER['HTTP_ACCEPT_LANGUAGE'] ?? '')) {
        return $message;
    }
    $fixed = [
        'unknown action' => 'acción desconocida',
        'empty search term' => 'el término de búsqueda está vacío',
        'invalid search term' => 'término de búsqueda no válido',
        'log file not found' => 'no se encontró el archivo de registro',
        'write requires POST' => 'la escritura requiere POST',
        'write header required' => 'falta la cabecera de escritura',
        'content too large' => 'el contenido es demasiado grande',
        'reload the page before saving' => 'recargue la página antes de guardar',
        'invalid switch' => 'interruptor no válido',
        'unknown switch' => 'interruptor desconocido',
        'unknown ACL file' => 'archivo ACL desconocido',
        'malformed line' => 'línea mal formada',
        'invalid IP' => 'IP no válida',
        'invalid epoch' => 'fecha epoch no válida',
        'ACL file busy' => 'el archivo ACL está ocupado',
        'toggles.conf busy' => 'toggles.conf está ocupado',
        'cannot create temp file' => 'no se puede crear el archivo temporal',
        'cannot recover expired authorizations' => 'no se pueden recuperar las autorizaciones vencidas',
        'move away the uhm-auth.txt directory' => 'mueva a otro lugar la carpeta uhm-auth.txt',
        'uhmtool.sh returned no data' => 'uhmtool.sh no devolvió datos',
        'toggles.conf: unsafe owner or permissions' => 'toggles.conf: propietario o permisos inseguros',
        'This script must be run as root' => 'Este script debe ejecutarse como root',
        'not saved: the list changed; reload it and repeat your edit' => 'no se guardó: la lista cambió; recárguela y repita la edición',
    ];
    return $fixed[$message] ?? preg_replace(
        ['/^cannot read /', '/^cannot save /', '/^cannot write /', '/^cannot load /', '/^cannot run /', '/^cannot fix (.+) perms$/', '/^missing dependency /', '/^invalid keys: /', '/^(\S+) not found$/'],
        ['no se puede leer ', 'no se puede guardar ', 'no se puede escribir ', 'no se puede cargar ', 'no se puede ejecutar ', 'no se pueden corregir los permisos de $1', 'falta la dependencia ', 'claves no válidas: ', 'no se encontró $1'],
        $message
    );
}

function fail(string $message, int $code = 400): void {
    http_response_code($code);
    echo json_encode(['error' => error_text($message)]);
    exit;
}

function send(array $data): void {
    if (is_string($data['error'] ?? null)) {
        $data['error'] = error_text($data['error']);
    }
    echo json_encode($data, JSON_UNESCAPED_SLASHES | JSON_INVALID_UTF8_SUBSTITUTE);
    exit;
}

// Last $count lines of the first $size bytes of a file, read backwards so the
// whole file is never loaded.
function last_lines(string $path, int $size, int $count): string {
    $handle = @fopen($path, 'rb');
    if ($handle === false) {
        return '';
    }
    $data = '';
    $pos = $size;
    while ($pos > 0 && substr_count($data, "\n") <= $count) {
        $step = min(65536, $pos);
        $pos -= $step;
        fseek($handle, $pos);
        $data = (string) fread($handle, $step) . $data;
    }
    fclose($handle);
    preg_match_all('/[^\n]*\n|[^\n]+$/D', $data, $found);
    return implode('', array_slice($found[0], -$count));
}

function log_rows(array $lines): array {
    $stamp = '\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}';
    $rows = [];
    foreach ($lines as $line) {
        if (preg_match('/^(' . $stamp . ') (INFO|WARNING|ERROR): (.*)/', $line, $m)) {
            $rows[] = ['ts' => $m[1], 'level' => $m[2], 'msg' => $m[3]];
        } elseif (preg_match('/^(' . $stamp . ') (.*)/', $line, $m)) {
            $rows[] = ['ts' => $m[1], 'level' => 'INFO', 'msg' => $m[2]];
        }
    }
    return $rows;
}

// Reads by byte offset instead of following the file, so a request always
// returns and the viewer keeps its own position between polls.
function log_tail(string $pos_arg, string $lines_arg, string $id_arg): void {
    $size = (int) filesize(UHM_LOG);
    // The inode and the first line identify the file behind UHM_LOG.
    $handle = @fopen(UHM_LOG, 'rb');
    if ($handle === false) {
        send(['error' => 'cannot read uhm.log']);
    }
    $id = md5(fstat($handle)['ino'] . ':' . fgets($handle));
    fclose($handle);
    $pos = preg_match('/^(0|[1-9][0-9]*)$/D', $pos_arg) && (int) $pos_arg <= $size ? (int) $pos_arg : 0;
    if ($id_arg !== '' && $id_arg !== $id) {
        $pos = 0;
    }
    $count = preg_match('/^(0|[1-9][0-9]*)$/D', $lines_arg) ? (int) $lines_arg : 200;
    $count = max(50, min(5000, $count));

    if ($pos === 0) {
        $previous = UHM_LOG . '.1';
        $older = is_file($previous) ? last_lines($previous, (int) filesize($previous), $count) : '';
        $joined = $older . last_lines(UHM_LOG, $size, $count);
        preg_match_all('/[^\n]*\n|[^\n]+$/D', $joined, $found);
        $chunk = implode('', array_slice($found[0], -$count));
        $rotated = true;
    } else {
        if ($pos >= $size) {
            send(['rows' => [], 'pos' => $size, 'id' => $id]);
        }
        $chunk = (string) file_get_contents(UHM_LOG, false, null, $pos, $size - $pos);
        $rotated = false;
    }

    // A line still being written is left for the next request.
    $end = strrpos($chunk, "\n");
    $partial = $end === false ? $chunk : substr($chunk, $end + 1);
    $lines = $end === false ? [] : explode("\n", substr($chunk, 0, $end));
    send(['rows' => log_rows($lines), 'pos' => $size - strlen($partial), 'rotated' => $rotated, 'id' => $id]);
}

// Searches every rotation, compressed ones included, oldest first.
function log_grep(string $term): void {
    if (!preg_match('/^[A-Za-z0-9\s.:\/@_-]+$/D', $term)) {
        send(['error' => 'invalid search term']);
    }
    $size = (int) filesize(UHM_LOG);
    $files = [];
    for ($rotation = 7; $rotation >= 2; $rotation--) {
        $files[] = UHM_LOG . '.' . $rotation . '.gz';
    }
    $files[] = UHM_LOG . '.1';
    $files[] = UHM_LOG;

    $matches = [];
    $deadline = time() + GREP_SECONDS;
    foreach ($files as $file) {
        // gzopen reads plain files too.
        $handle = is_file($file) ? @gzopen($file, 'rb') : false;
        if ($handle === false) {
            continue;
        }
        while (time() < $deadline && ($line = gzgets($handle)) !== false) {
            if (stripos($line, $term) === false) {
                continue;
            }
            $matches[] = rtrim($line, "\n");
            if (count($matches) > MAX_GREP_LINES) {
                array_shift($matches);
            }
        }
        gzclose($handle);
    }
    send(['rows' => log_rows($matches), 'offset' => $size, 'grep' => true]);
}

function log_status(): void {
    $process = proc_open(['systemctl', 'status', 'uhmd.service'], [1 => ['pipe', 'w'], 2 => ['redirect', 1]], $pipes);
    $output = '';
    if (is_resource($process)) {
        $output = (string) stream_get_contents($pipes[1]);
        fclose($pipes[1]);
        proc_close($process);
    }
    $field = function (string $pattern) use ($output): string {
        return preg_match($pattern, $output, $m) ? rtrim($m[1]) : '';
    };
    send([
        'active' => (int) str_contains($output, 'Active: active (running)'),
        'pid'    => $field('/Main PID:\s+(\d+)/'),
        'uptime' => $field('/Active:.*;\s+(.+)/'),
        'mem'    => $field('/Memory:\s+([^(\n]+)/'),
        'cpu'    => $field('/CPU:\s+(.+)/'),
        'log'    => UHM_LOG,
    ]);
}

$group  = get_param('g');
$action = get_param('a');

if (!isset($actions[$group]) || !in_array($action, $actions[$group], true)) {
    fail('unknown action');
}

if ($group === 'log') {
    if ($action === 'status') {
        log_status();
    }
    if ($action === 'grep' && trim(get_param('q')) === '') {
        fail('empty search term');
    }
    if (!is_file(UHM_LOG)) {
        send(['error' => 'log file not found']);
    }
    if (!is_readable(UHM_LOG)) {
        send(['error' => 'cannot read uhm.log']);
    }
    if ($action === 'grep') {
        log_grep(trim(get_param('q')));
    }
    log_tail(get_param('pos', '0'), get_param('lines', '200'), get_param('id'));
}

// Arguments are passed as a separate argv entry each, never interpolated
// into a shell string, so a crafted value cannot reach the shell.
$args = [$group, '--' . $action];
$body = null;

switch ($group . ':' . $action) {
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
$answer = json_decode($stdout, true);
if ($stdout === '' || $answer === null) {
    fail('uhmtool.sh returned no data', 500);
}
if (is_array($answer) && isset($answer['error'])) {
    send($answer);
}

echo $stdout;
