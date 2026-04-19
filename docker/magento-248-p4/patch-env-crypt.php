<?php
/**
 * One-shot: set crypt key in app/etc/env.php (run inside container as root).
 * Usage: php /path/to/patch-env-crypt.php <hex-or-base64-key>
 */
$f = '/var/www/html/app/etc/env.php';
$key = $argv[1] ?? '';
if ($key === '' || !is_readable($f)) {
    fwrite(STDERR, "Usage: php patch-env-crypt.php <crypt_key>\n");
    exit(1);
}
$d = include $f;
$d['crypt']['key'] = $key;
$out = "<?php\nreturn " . var_export($d, true) . ";\n";
if (file_put_contents($f, $out) === false) {
    fwrite(STDERR, "Write failed\n");
    exit(1);
}
chown($f, 1000);
chgrp($f, 1000);
chmod($f, 0640);
echo "OK: crypt key updated.\n";
