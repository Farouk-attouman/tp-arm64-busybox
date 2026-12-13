# Rapport technique : Linux minimal ARM64, de QEMU au Raspberry Pi

Farouk Attouman, La Plateforme, Marseille, décembre 2026.
Dépôt : https://github.com/Farouk-attouman/tp-arm64-busybox

Le README décrit la construction et la séquence de démarrage. Ce rapport explique les choix d'administration et de sécurité, analyse les limites du serveur `httpd` de BusyBox et revient sur les incidents rencontrés et la façon dont je les ai diagnostiqués.

## Résultat

Les trois livrables sont atteints. La machine QEMU `virt` démarre jusqu'à un shell BusyBox sans Kernel Panic, même si on quitte le shell. Elle sert une page PHP dynamique que j'ai ouverte depuis le navigateur de la machine Windows qui héberge ma Debian. Enfin, le Raspberry Pi 3B émulé démarre depuis sa carte SD, obtient son adresse par DHCP et sert la même page, avec les mêmes binaires BusyBox et PHP (empreintes `sha256sum` identiques).

Je n'avais pas de Raspberry Pi. La partie Raspberry Pi a donc été faite avec la machine `raspi3b` de QEMU, ce qui a des conséquences que je détaille plus bas.

## Choix d'administration et de sécurité

### Compilation statique

BusyBox (1,3 Mo) et `php-cgi` (7,8 Mo) sont liés en statique avec musl, la bibliothèque C de la chaîne Bootlin. La cible n'a donc ni `/lib` ni chargeur dynamique. J'ai choisi musl plutôt que glibc parce que glibc gère mal le statique, en particulier pour la résolution DNS, dont `ntpd` a eu besoin à la fin du projet.

L'intérêt pour la sécurité est qu'il n'y a aucune bibliothèque partagée à remplacer et aucune variable du type `LD_PRELOAD` à détourner. Le statique a aussi rendu le portage possible : à la semaine 3, seuls le noyau et le Device Tree ont changé, et les binaires de la semaine 2 ont tourné tels quels sur le Pi. Le défaut est que chaque binaire contient sa propre copie de musl. Une faille dans musl obligerait à recompiler BusyBox et PHP, puis à redéployer l'image.

### Pas de gestionnaire de paquets sur la cible

La cible contient exactement ce que les scripts y mettent. Un attaquant qui obtiendrait un shell ne pourrait pas installer d'outils avec `apt`. Le système est entièrement décrit par une vingtaine de fichiers (moins de 5 Ko dans Git) et se reconstruit à l'identique, puisque toutes les versions sont fixées, y compris le commit du noyau Raspberry Pi. La contrepartie est qu'il n'y a pas de mise à jour à chaud : il faut reconstruire l'image et la réinstaller. C'est le fonctionnement habituel des équipements embarqués.

### Lecture seule

Sur la machine `virt`, la racine est un initramfs en RAM : une modification disparaît au redémarrage. Sur le Pi, la racine est la partition 2 de la carte SD, montée en lecture seule. Même root ne peut pas modifier `/init`, PHP ou `php.ini` pendant que le système tourne. Deux endroits seulement sont inscriptibles : `/tmp`, un tmpfs de 1 Mo, et `/var/log`, la partition 3 réservée aux journaux. Tous les deux sont montés avec `nosuid`, `nodev` et `noexec`. J'ai vérifié `noexec` en essayant de lancer un script déposé dans `/tmp` : `Permission denied`, alors que le fichier avait le droit d'exécution.

J'ai écarté overlayfs pour garder cette séparation. Un overlay rend toute la racine modifiable, `/init` compris, alors que seuls les journaux et la configuration DNS ont besoin de changer.

### Moindre privilège

Tout le build se fait en simple utilisateur. `sudo` n'apparaît que dans `08-carte-sd.sh`, devant les commandes qui touchent aux périphériques de stockage (loop, `mkfs`, `mount`). Les fichiers de la cible sont créés avec `umask 022` puis donnés à root. Un audit avec `find rootfs ! -type l -perm -g+w` ne trouve aucun fichier modifiable par son groupe.

`httpd` ouvre le port 80 en root, ce qui est obligatoire pour un port inférieur à 1024, puis devient l'utilisateur `www`, qui n'a ni shell ni mot de passe. Les `php-cgi` lancés pour chaque requête héritent de ces droits. Les fichiers du site appartiennent à root en `644`. J'ai simulé un attaquant qui contrôlerait le serveur web avec `su -s /bin/sh www -c "echo pirate > /var/www/index.php"` : `Permission denied`. Le même test sur `/var/log/messages` échoue aussi, donc un attaquant passé par le site ne peut pas effacer ses traces.

### Réduction de la surface d'attaque

PHP est compilé avec `--disable-all` et ne contient que treize modules. Il n'a ni base de données, ni `curl`, ni sockets. Le JIT d'OPcache et celui de PCRE sont désactivés : aucune zone mémoire n'est à la fois inscriptible et exécutable. `php.ini` masque la version (`expose_php = Off`, vérifié avec `wget -S`), cache les erreurs aux visiteurs et interdit l'ouverture d'URL distantes, ce qui ferme les attaques SSRF par `file_get_contents`.

Sur le Pi, l'overlay `disable-bt` coupe le Bluetooth. Il m'a d'abord servi à récupérer le port série (voir les incidents), mais il retire aussi une radio inutile pour un serveur web.

Il reste deux portes que je n'ai pas fermées. BusyBox a été configuré avec `defconfig` et contient des applets comme `telnetd`, `ftpd` ou `dpkg` : il faudrait les désactiver dans son `.config`. Le noyau du Pi garde le support des modules : avec `CONFIG_MODULES=n`, un attaquant devenu root ne pourrait plus y charger de code.

### Exposition réseau maîtrisée

La machine virtuelle est derrière le NAT de QEMU (mode `user`). Elle peut joindre l'extérieur, mais rien ne peut la joindre sans une redirection déclarée. J'en ai déclaré une seule : le port 8080 de la Debian vers le port 80 de la machine virtuelle. Le port 8080 plutôt que le 80 permet à QEMU de tourner sans les droits root.

Pendant les tests, j'ai fait attention à ce que mes outils n'écoutent qu'en local. Le serveur Python de l'étape 7 écoutait d'abord sur toutes les interfaces, ce qui exposait mon dossier de travail au réseau ; je l'ai ensuite lancé avec `--bind 127.0.0.1`. Le récepteur des journaux écoute lui aussi sur `127.0.0.1`. Sans cela, n'importe qui sur le réseau aurait pu y injecter de fausses lignes.

## Le serveur httpd de BusyBox

| Limite | Risque | Acceptable ? |
|---|---|---|
| Pas de HTTPS | Tout circule en clair et peut être lu ou modifié en chemin | Oui sur un réseau interne de confiance. Non sur Internet, ou dès qu'il y a une authentification ou des données personnelles |
| Pas d'hôtes virtuels | Un seul site par serveur | Oui, il n'y a qu'un site |
| CGI simplifié | `REDIRECT_STATUS` n'est pas transmis à PHP, `index.php` n'est pas servi par défaut | Oui, après justification et tests (voir les incidents) |
| Un processus `php-cgi` par requête | Beaucoup de requêtes simultanées peuvent saturer le Pi | À surveiller : c'est une limite de capacité |
| Pas de limitation du nombre de connexions ni du débit | Déni de service facile | Non pour une exposition publique |

Mon avis est que ce serveur convient pour un équipement sur un réseau interne, par exemple pour afficher un état ou une page de supervision. Pour une exposition sur Internet, il faudrait au minimum placer devant lui un reverse proxy qui gère TLS et limite les connexions, et ne laisser `httpd` écouter que sur l'interface qui mène à ce proxy.

## Supervision

La console série est le premier outil de diagnostic. Sur la machine `virt` comme sur le Pi émulé, elle s'affiche dans le terminal. Sous QEMU `raspi3b`, tout ce qu'elle affiche est aussi enregistré dans `demarrage-pi.log` grâce à `tee`, ce qui permet de relire un démarrage avec `grep` après coup. Quand le démarrage restait muet, l'option `earlycon` du noyau m'a permis de voir ses premiers messages (voir les incidents).

Une fois le système démarré, `syslogd` réunit dans `/var/log/messages` les messages du noyau (via `klogd`), de `udhcpc`, de `ntpd` et le journal d'accès de `httpd` (via `logger`). La rotation à 200 Ko, avec trois anciens fichiers, borne la place prise à environ 800 Ko : la partition ne peut pas se remplir, et la carte SD s'use moins. Après un redémarrage, le fichier contient deux lignes `syslogd started`, ce qui prouve que les journaux survivent.

Une copie de chaque ligne part en UDP vers la Debian. J'ai vidé le journal du Pi en root, comme le ferait un attaquant : les lignes déjà parties étaient toujours sur la Debian.

Le Pi n'a pas d'horloge matérielle. Avant que `ntpd` corrige l'heure, les lignes sont datées du 1er janvier 1970, et dans le journal on voit le saut de date au moment de la correction. Comme chaque démarrage repart de 1970, on ne peut pas classer les démarrages par leur date. Raspberry Pi OS contourne ce problème en sauvegardant l'heure à l'extinction (`fake-hwclock`).

## Incidents et diagnostic

### Kernel Panic

J'ai rencontré trois Kernel Panics différents. Les distinguer m'a servi de méthode pendant tout le projet :

| Message | Ce qui s'est passé |
|---|---|
| `VFS: Unable to mount root fs on unknown-block(0,0)` | Pas d'initramfs, ou pas de `/init` dedans : le noyau cherche un disque |
| `No working init found` (`error -2` ou `-13`) | `/init` existe mais ne peut pas être lancé : fichier ou chargeur introuvable, ou droit d'exécution manquant |
| `Attempted to kill init!` | `/init` a démarré puis s'est terminé |

La ligne `Run /init as init process` sert de repère. Un problème qui survient avant elle vient du noyau. Après elle, il vient du rootfs ou de `/init`.

Le panic le plus difficile est arrivé au premier démarrage du Pi émulé. Rien ne s'affichait. Avec `earlycon`, j'ai obtenu `Attempted to kill init! exitcode=0x00000100` : `/init` avait quitté de lui-même avec le code 1, sans aucun message d'erreur. Le journal montrait `Warning: unable to open an initial console` et aucune ligne `console [...] enabled`. `/init` n'avait donc pas de console, la redirection `exec 0</dev/console` avait échoué, et le script s'était arrêté sans pouvoir rien afficher. En cherchant les lignes sur les ports série, j'ai trouvé deux causes. Le port PL011 était réservé à la puce Bluetooth par le Device Tree (`serial serial0: tty port ttyAMA1 registered`), et le mini UART refusait de démarrer (`error -EINVAL: unable to register 8250 port`) parce que son horloge, que le noyau demande au firmware du GPU, valait zéro. QEMU n'émule qu'un faux firmware (`Firmware hash is 0000...`). J'ai donc appliqué l'overlay `disable-bt` avec `fdtoverlay`, ce que le firmware d'un vrai Pi fait à partir de `config.txt`. Le PL011 est devenu `ttyAMA0` et la console a fonctionné.

Cet incident m'a aussi montré un défaut de `/init` : sans console, il entraînait tout le système dans sa chute. Il teste maintenant la console dans un sous-shell avant de s'en servir. J'ai vérifié en démarrant avec un port série inexistant (`console=ttyAMA5`) : pas de panic, et la page était toujours servie.

### Échec DHCP

Sur le Pi émulé, l'interface restait sans adresse et sans route, et `udhcpc` n'apparaissait pas dans `ps`. Le journal de démarrage contenait `udhcpc: SIOCGIFINDEX: No such device` : `udhcpc` avait été lancé sur `eth0`, qui n'existait pas. La carte USB émulée par QEMU s'appelle `usb0`, parce que son adresse MAC (`52:54:00:...`) est « administrée localement ». J'ai remplacé le nom fixe par une boucle qui cherche `eth0` puis `usb0` dans `/sys/class/net`.

Ça n'a pas suffi, cette fois sans aucun message. En comparant les heures, j'ai vu que `/init` démarrait vers 4,8 s alors que `usb0` n'apparaissait qu'à 6,27 s : la carte réseau est sur le bus USB, qui est détecté en tâche de fond. J'ai lancé `udhcpc` à la main une fois la carte présente, et il a obtenu `10.0.2.15` : seul le moment posait problème. `/init` attend maintenant jusqu'à 10 secondes que la carte apparaisse, sur le même principe que `rootwait` pour la carte SD. Le problème existerait aussi sur un vrai Pi 3B, dont la puce Ethernet est sur le bus USB.

### Erreurs CGI

À l'étape 9, `wget` renvoyait `bad header line: <b>Security Alert!</b> The PHP CGI cannot be accessed directly`, alors que le journal de `httpd` montrait `cgi response:200`. Le serveur web fonctionnait donc. C'était PHP qui refusait de s'exécuter, et comme il écrivait son message sans en-têtes HTTP, le client ne pouvait pas lire la réponse. La protection `cgi.force_redirect` exige la variable `REDIRECT_STATUS`, que `httpd` de BusyBox ne transmet pas. Elle existe pour empêcher qu'on appelle le binaire PHP directement par une URL, quand il est placé dans un `cgi-bin`. Je l'ai désactivée parce que cette attaque est impossible ici : `php-cgi` est dans `/usr/bin`, en dehors de la racine web, et il n'y a pas de `cgi-bin`. Je l'ai vérifié : `/cgi-bin/php-cgi` renvoie 404 et `/../usr/bin/php-cgi` renvoie 400.

Plus tôt, un test avait affiché `Status: 404 Not Found` et `No input file specified`. Dans ce cas, PHP est bien lancé, mais il ne trouve pas le script : c'est le chemin qu'il faut vérifier.

### Construction

La compilation du noyau s'est arrêtée sur `fixdep: error opening file: drivers/acpi/acpica/.evxfregn.o.d` après une coupure de la machine pendant le build. Des fichiers étaient restés à moitié écrits. J'ai résolu le problème avec `make clean` et en passant à `-j4` pour moins faire chauffer le processeur.

PHP refusait de compiler avec `unknown type name 'off64_t'` dans `main/streams/cast.c`. En compilation croisée, `configure` ne peut pas exécuter ses programmes de test, qui sont en ARM : il a supposé le comportement de glibc, alors que musl ne fournit `off64_t` que si on le demande. La correction a été d'ajouter `CFLAGS="-O2 -D_LARGEFILE64_SOURCE"` à `configure`, puis de lancer `make distclean` pour tout recompiler avec les mêmes options.

### Réseau de test

`Could not set up host forwarding rule 'tcp::8080-:80'` voulait dire qu'une ancienne machine virtuelle occupait encore le port 8080 (`ss -ltnp` l'a montré). Pour le journal distant, la version traditionnelle de `nc` ne recevait plus rien au bout de quelques minutes : en UDP, elle s'attache au premier expéditeur, et QEMU avait changé de port d'envoi entre-temps. Aucune erreur n'apparaissait, ni du côté du Pi, ni du côté de la Debian. C'est le principal défaut d'UDP pour des journaux.

## Limites et suites possibles

L'image n'a pas été testée sur un vrai Raspberry Pi. Le démarrage par le GPU, `config.txt` et `cmdline.txt` ne sont pas utilisés par QEMU, et les fichiers du firmware (`bootcode.bin`, `start.elf`, `fixup.dat`) ne sont pas dans l'image. Sous QEMU, le mini UART, les GPIO gérées par le firmware et le Wi-Fi ne fonctionnent pas. Le noyau les signale au démarrage, sans conséquence pour le service.

Le journal distant est une démonstration du principe. En production, il faudrait syslog sur TCP avec TLS vers un serveur de journaux dédié, que ses propres administrateurs protègent. J'ai d'ailleurs écrasé une fois ma copie distante en relançant le récepteur sans l'option d'ajout de `tee` : la machine qui reçoit les journaux doit être protégée, elle aussi.

Sur le réseau de l'école, l'adresse du Pi changerait à chaque démarrage. La solution propre serait une réservation DHCP associée à son adresse MAC, demandée à l'administrateur réseau. La console série reste le moyen de la retrouver sans dépendre du réseau.

Les autres pistes sont déjà citées plus haut : retirer les applets BusyBox inutiles, compiler le noyau sans support des modules, placer un reverse proxy TLS devant `httpd`, et sauvegarder l'heure à l'extinction.

## Compétences mobilisées

| Compétence | Où dans le projet |
|---|---|
| BC01·C1 Chaîne de compilation croisée, build reproductible | Toolchain Bootlin figée, versions et commit fixés, scripts numérotés, `scripts/config` et `sed` à la place des menus |
| BC01·C2, C4 Infrastructure virtualisée, réseau | QEMU `virt` et `raspi3b`, NAT, `hostfwd`, VirtIO, carte réseau USB |
| BC01·C3 Système Linux minimal | Noyaux, initramfs, carte SD à trois partitions, `/init` |
| BC02·C5, C6 Solution applicative | `httpd` et `php-cgi` statique, configuration CGI, `php.ini` |
| BC02·C7 Supervision minimale | Console série, `earlycon`, journal de démarrage, `syslogd`, journal distant |
| BC03·C8, C9 Surface d'attaque, moindre privilège | Statique, lecture seule, `www`, `noexec`, PHP réduit, pas de JIT, Bluetooth coupé |
| BC03·C10 Diagnostic d'incident | Kernel Panic, échec DHCP et erreurs CGI ci-dessus |
