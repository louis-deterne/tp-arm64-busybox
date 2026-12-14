<?php
echo "<h1>Linux embarqué ARM64</h1>";
echo "<p>Machine : " . php_uname('n') . " (" . php_uname('m') . ")</p>";
echo "<p>Noyau : " . php_uname('r') . "</p>";
echo "<p>PHP " . PHP_VERSION . "</p>";
echo "<p>Date : " . date('d/m/Y H:i:s') . "</p>";
echo "<p>Uptime : " . round((float) file_get_contents('/proc/uptime')) . " s</p>";
echo "<p>Votre IP vue par le serveur : " . htmlspecialchars($_SERVER['REMOTE_ADDR']) . "</p>";
