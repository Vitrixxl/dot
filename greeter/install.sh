#!/bin/sh
# Installe le greeter Dot pour greetd, et la police Doto pour tout le PC. À lancer avec sudo :
#   sudo ~/.config/quickshell/greeter/install.sh
# Retour en arrière : sudo cp /etc/greetd/config.toml.before-dot /etc/greetd/config.toml
set -eu
src=$(cd "$(dirname "$0")/.." && pwd)

# Le greeter tourne en utilisateur « greeter » : il ne lit pas le dossier personnel.
install -d /etc/greetd/dot
install -m644 "$src/greeter/shell.qml" /etc/greetd/dot/shell.qml
for f in Theme DotText DotClock DotGrid Caps Icon IconButton; do
    install -m644 "$src/$f.qml" "/etc/greetd/dot/$f.qml"
done
install -Dm644 "$src/fonts/Doto.ttf" /usr/local/share/fonts/dot/Doto.ttf
fc-cache -f /usr/local/share/fonts/dot >/dev/null

# Son état (dernier utilisateur, dernière session) : le greeter a / pour dossier.
install -d -o greeter -g greeter -m700 /var/lib/dot-greeter

[ -e /etc/greetd/config.toml.before-dot ] || cp /etc/greetd/config.toml /etc/greetd/config.toml.before-dot
cat > /etc/greetd/config.toml <<'TOML'
# Greeter Dot (Quickshell dans cage), installé par ~/.config/quickshell/greeter/install.sh.
# Avant : /etc/greetd/config.toml.before-dot
[terminal]
vt = 1

[default_session]
# cage -s garde Ctrl+Alt+Fn : une console texte reste toujours à un raccourci.
command = "env XKB_DEFAULT_LAYOUT=fr QT_WAYLAND_DISABLE_WINDOWDECORATION=1 QT_SCALE_FACTOR=1.25 XDG_STATE_HOME=/var/lib/dot-greeter XDG_CACHE_HOME=/var/lib/dot-greeter/cache XDG_DATA_HOME=/var/lib/dot-greeter/data cage -s -- qs -p /etc/greetd/dot"
user = "greeter"
TOML
echo "Greeter Dot installé ; il s'affichera au prochain démarrage de greetd."
