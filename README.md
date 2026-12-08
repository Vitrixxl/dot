# Dot

A quiet desktop for [Hyprland](https://hypr.land), in black, dots and one red. Written for [Quickshell](https://quickshell.org).

![The control center and the package manager](.github/dot.png)

- **The island**: clock and workspaces, which unfold into the launcher, the control center, the clipboard, the power menu and notifications.
- **Packages**: a window for `yay`. Update everything with one password, search, install, remove. The password stays in memory, 15 minutes at most.
- **Monitor**: cores, GPU, memory, network, processes.
- Lock screen, overview, screenshots, screen recording, and a matching greeter for `greetd`.

## Install

On Arch, [my dotfiles](https://github.com/Vitrixxl/dotfiles) set up the whole thing, key bindings included. Dot alone:

```sh
yay -S --needed quickshell cage greetd ttf-material-symbols-variable otf-geist otf-geist-mono networkmanager bluez upower \
  power-profiles-daemon brightnessctl hyprsunset grim wl-clipboard cliphist wf-recorder libnotify xdg-terminal-exec pacman-contrib python
git clone https://github.com/Vitrixxl/dot.git ~/.config/quickshell
sudo ~/.config/quickshell/greeter/install.sh   # the Doto font, and the greeter
sudo systemctl enable --force greetd           # only if you want the greeter
```

Start `~/.config/quickshell/bin/dot-shell` with Hyprland, then bind keys to `qs ipc call <target> <function>`; `qs ipc show` lists them:

```sh
qs ipc call island launcher     # control, wifi, bluetooth, sound, clipboard, power, packages, monitor
qs ipc call lock lock
qs ipc call overview toggle
qs ipc call shot take region true
```

The font [Doto](https://fonts.google.com/specimen/Doto) is under the [OFL](fonts/OFL.txt); `qrcode.js` is Kazuhiko Arase's, under MIT.
