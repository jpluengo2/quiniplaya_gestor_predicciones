<?php
declare(strict_types=1);

/**
 * La Quiniplaya — Visualizador Web
 * Micro-API de solo lectura para listar los archivos .json y .md
 * depositados por FileZilla en la carpeta ./repositorio/
 * ordenados del más reciente al más antiguo (mtime DESC).
 */

header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: no-store, no-cache, must-revalidate, max-age=0');
header('Pragma: no-cache');
header('Expires: 0');
header('X-Content-Type-Options: nosniff');

$repoDir = __DIR__ . DIRECTORY_SEPARATOR . 'repositorio';
$allowedExtensions = ['json', 'md'];
$files = [];

if (is_dir($repoDir) && is_readable($repoDir)) {
    $entries = scandir($repoDir);
    if (is_array($entries)) {
        foreach ($entries as $entry) {
            if ($entry === '.' || $entry === '..' || $entry === '' || $entry[0] === '.') {
                continue;
            }
            $fullPath = $repoDir . DIRECTORY_SEPARATOR . $entry;
            if (!is_file($fullPath) || !is_readable($fullPath)) {
                continue;
            }
            $ext = strtolower(pathinfo($entry, PATHINFO_EXTENSION));
            if (!in_array($ext, $allowedExtensions, true)) {
                continue;
            }
            $mtime = filemtime($fullPath);
            $size = filesize($fullPath);
            $files[] = [
                'name' => $entry,
                'extension' => $ext,
                'size' => $size === false ? 0 : (int) $size,
                'mtime' => $mtime === false ? 0 : (int) $mtime,
            ];
        }
    }
}

usort($files, static function (array $a, array $b): int {
    $cmp = $b['mtime'] <=> $a['mtime'];
    if ($cmp !== 0) {
        return $cmp;
    }
    return strcmp($a['name'], $b['name']);
});

echo json_encode([
    'ok' => true,
    'generatedAt' => date(DATE_ATOM),
    'files' => $files,
], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
