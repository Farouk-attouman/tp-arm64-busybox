<?php
echo "<h1>Serveur ARM64, BusyBox + PHP</h1>";
echo "<p>Date : " . date("d/m/Y H:i:s") . "</p>";
echo "<p>Votre adresse ip : " . $_SERVER["REMOTE_ADDR"] . "</p>";
echo "<p>PHP " . PHP_VERSION . " sur " . php_uname("m") . "</p>";
