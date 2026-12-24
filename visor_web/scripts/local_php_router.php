<?php
declare(strict_types=1);

/**
 * Enrutador PHP local para simular exactamente la ruta de producción:
 * http://127.0.0.1:8088/visor_quiniela/index.html
 * sirviendo los archivos compilados en visor_web/build/web/
 */

$buildWebDir = realpath(__DIR__ . DIRECTORY_SEPARATOR . '..' . DIRECTORY_SEPARATOR . 'build' . DIRECTORY_SEPARATOR . 'web');
if ($buildWebDir === false) {
    http_response_code(500);
    echo 'No existe build/web. Ejecuta primero build_web_release.ps1.';
    exit;
}

$uriPath = parse_url($_SERVER['REQUEST_URI'] ?? '/', PHP_URL_PATH);
$uriPath = is_string($uriPath) ? rawurldecode($uriPath) : '/';

if ($uriPath === '/' || $uriPath === '/visor_quiniela' || $uriPath === '/visor_quiniela/') {
    header('Location: /visor_quiniela/index.html', true, 302);
    exit;
}

$prefix = '/visor_quiniela/';
if (strpos($uriPath, $prefix) !== 0) {
    http_response_code(404);
    echo 'Usa la ruta /visor_quiniela/index.html';
    exit;
}

$relative = substr($uriPath, strlen($prefix));
if ($relative === '' || $relative === false) {
    $relative = 'index.html';
}

if (strpos($relative, '..') !== false) {
    http_response_code(403);
    echo 'Forbidden';
    exit;
}

$targetFile = realpath($buildWebDir . DIRECTORY_SEPARATOR . str_replace('/', DIRECTORY_SEPARATOR, $relative));
if ($targetFile === false || strpos($targetFile, $buildWebDir) !== 0 || !is_file($targetFile)) {
    http_response_code(404);
    echo 'Not Found: ' . htmlspecialchars($relative, ENT_QUOTES, 'UTF-8');
    exit;
}

if (strtolower(pathinfo($targetFile, PATHINFO_EXTENSION)) === 'php') {
    require $targetFile;
    exit;
}

$mimeMap = [
    'html' => 'text/html; charset=utf-8',
    'js'   => 'application/javascript; charset=utf-8',
    'mjs'  => 'application/javascript; charset=utf-8',
    'css'  => 'text/css; charset=utf-8',
    'json' => 'application/json; charset=utf-8',
    'md'   => 'text/markdown; charset=utf-8',
    'png'  => 'image/png',
    'jpg'  => 'image/jpeg',
    'jpeg' => 'image/jpeg',
    'svg'  => 'image/svg+xml',
    'ico'  => 'image/x-icon',
    'wasm' => 'application/wasm',
    'ttf'  => 'font/ttf',
    'otf'  => 'font/otf',
    'woff' => 'font/woff',
    'woff2' => 'font/woff2',
];

$ext = strtolower(pathinfo($targetFile, PATHINFO_EXTENSION));
$contentType = $mimeMap[$ext] ?? 'application/octet-stream';

header('Content-Type: ' . $contentType);
if (in_array($ext, ['html', 'json', 'md', 'js'], true)) {
    header('Cache-Control: no-store, no-cache, must-revalidate, max-age=0');
    header('Pragma: no-cache');
}

readfile($targetFile);
