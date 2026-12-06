# jfx-linux-lab

> [!WARNING]
> This project was generated with AI. Its code and documentation were written
> by an AI assistant: review them before you rely on them, and expect mistakes.

A tool for building and testing JavaFX (OpenJFX) on many Linux environments from
one machine. It builds OpenJFX from your sources, and runs the system tests, or a
manual test, on the distributions and desktops you choose, using
[Toolbx](https://containertoolbx.org). Your running desktop and your own build
stay untouched.

## Quick start

With the OpenJFX sources in `~/jfx`, and `toolbox`, `podman` and `rsync` on the host
(see [Requirements](#requirements)):

```sh
# Build the SDK on Ubuntu 22.04
./jfx-linux-lab --distros=ubuntu:22.04 --source=$HOME/jfx --build-only

# Or the complete SDK, with media and WebKit (an hour or more the first time)
./jfx-linux-lab --distros=ubuntu:22.04 --source=$HOME/jfx --build-only --full

# Run some system tests with that build, with no window on your desktop
./jfx-linux-lab --distros=ubuntu:22.04 --headless --tests='test.robot.javafx.stage.*'

# Run all the system tests (about an hour)
./jfx-linux-lab --distros=ubuntu:22.04 --headless
```

The first run asks before it creates the container and installs what it needs. The SDK
is in `~/.cache/jfx-linux-lab/workspace/ubuntu-22.04/build/sdk`, and each run writes its
results in `results/` (see [Results](#results)).

## Requirements

On the host:

* Linux with `toolbox` and `podman`, which run the containers, and `rsync`, which copies
  the sources. jfx-linux-lab stops when one of them is missing:

  ```sh
  sudo dnf install toolbox podman rsync      # Fedora
  sudo apt install podman-toolbox rsync      # Ubuntu and Debian
  sudo pacman -S toolbox rsync               # Arch
  ```

* A POSIX shell and the usual GNU tools (`awk`, `diff`, `sed`, `tail`), which most
  distributions have by default.
* The sources of OpenJFX for `--source`, or a JavaFX SDK for `--sdk` with `--manual`.
* A graphical session, unless you use `--headless`.
* Internet access for the first run of each distribution, and for `rhel`, a subscribed host.
* Disk space: about 1 GB for each workspace and 2.5 GB for the Gradle caches, besides the
  containers. The whole build, with media and WebKit (`--full`), takes many GB more.

Nothing else is needed on the host: not Java, Gradle or Python. The packages of the build
and of the desktops, the OpenJDK, and the Python that `lib/approve.py` runs with are
installed in each container, which asks first, unless `--yes` is given. The OpenJDK is the
version of `jfx.build.jdk.version.min` of the sources. When a distribution does not package
it (such as 24, which is not LTS), a newer OpenJDK of the container is used, which the
Gradle of the sources may not run on: then give an OpenJDK of that version on the host with
`--jdk=DIR`.

## How it works

[Toolbx](https://containertoolbx.org) (the `toolbox` command) creates Linux
containers, based on Podman, that are integrated with your machine: a container has
your user and home directory, and can open windows on your desktop. A Fedora host
can run an Ubuntu or Arch userspace without a virtual machine.

That lets jfx-linux-lab build and test JavaFX against the real GTK, compositor and X
server of each distribution. For each distribution, it:

1. creates a container named `jfx-linux-lab-DISTRO-RELEASE`, if there is none, and
   installs the packages and the JDK it needs (it asks first, unless `--yes` is given);
2. with `--source`, copies the sources to a workspace under `~/.cache/jfx-linux-lab` and
   builds them inside the container;
3. for each desktop, starts a nested session, runs the tests in it, and closes it.

The first run of a distribution needs `--source`, to build its workspace. After that,
the tests use that build until you give `--source` again. Without `--distros`, the
distribution of the host is used; without `--desktops`, GNOME.

Run jfx-linux-lab on the host, not inside a toolbox. The containers are regular toolbox
containers, so you can also open one yourself:

```sh
./jfx-linux-lab --list                    # the containers of jfx-linux-lab
toolbox enter jfx-linux-lab-ubuntu-24.04  # a shell in one of them
podman rm -f jfx-linux-lab-ubuntu-24.04   # remove one (its workspaces stay in ~/.cache/jfx-linux-lab)
```

## Step by step

### Building

Start with the SDK of one distribution: `--build-only` builds it, with no desktop,
session or test, and no packages but those of the build. The SDK is in
`~/.cache/jfx-linux-lab/workspace/DISTRO-RELEASE/build/sdk`.

```sh
# The SDK on Ubuntu 24.04, in ~/.cache/jfx-linux-lab/workspace/ubuntu-24.04/build/sdk
./jfx-linux-lab --distros=ubuntu:24.04 --source=$HOME/jfx --build-only

# The same on two distributions, creating the containers without asking
./jfx-linux-lab --distros=fedora:44,ubuntu:24.04 --source=$HOME/jfx --build-only --yes
```

#### With media and WebKit

By default the natives of media and WebKit are not built, and the tests of WebKit need
`--skip-webkit`. `--full` builds the whole of JavaFX (`-PCOMPILE_MEDIA=true
-PCOMPILE_WEBKIT=true`), and installs in the container what it needs: CMake, Ninja, Perl,
Python, Ruby, gperf, bison and flex for WebKit, and ALSA and the FFmpeg of the
distribution for media. RHEL has no FFmpeg: there the build makes stubs of it
(`-PBUILD_LIBAV_STUBS=true`), and Ninja and gperf come from CodeReady Builder, which
jfx-linux-lab enables. WebKit takes an hour or more the first time.

```sh
# The whole SDK, with media and WebKit, on Ubuntu 24.04
./jfx-linux-lab --distros=ubuntu:24.04 --source=$HOME/jfx --full --build-only

# Then the tests of WebKit with that build
./jfx-linux-lab --distros=ubuntu:24.04 --headless --tests='test.javafx.scene.web.*'

# Build and test at once
./jfx-linux-lab --distros=ubuntu:24.04 --source=$HOME/jfx --full --headless
```

Each compiler job of WebKit takes up to 3 GB. With `--full`, the jobs at a time are the
memory available divided by 3 GB (and by the builds of `--parallel`), up to the number of
CPUs; `--jobs=N` sets them, also without `--full`:

```sh
./jfx-linux-lab --distros=ubuntu:20.04 --source=$HOME/jfx --full --build-only --jobs=6
```

A workspace built with `--full` stays whole: the next runs, and `--source` without
`--full`, keep building and testing it with media and WebKit. `--clean` without `--full`
builds it without them again.

#### More build options

```sh
# Build and run all the system tests, on the distribution of the host, with GNOME
./jfx-linux-lab --source=$HOME/jfx

# Rebuild the workspace as it is, without copying the sources
./jfx-linux-lab --build --no-sync

# Clean build
./jfx-linux-lab --source=$HOME/jfx --clean

# Another version of the OpenJDK of each distribution
./jfx-linux-lab --source=$HOME/jfx --distros=fedora:44,arch --jdk-version=26

# A JDK of the host, for all the distributions
./jfx-linux-lab --source=$HOME/jfx --jdk=$HOME/jdks/jdk-26
```

### Running the system tests

```sh
# All the system tests, with the build of the workspace, with no window on your desktop
./jfx-linux-lab --headless

# Only some tests: a package, or a single test
./jfx-linux-lab --headless --tests='test.robot.javafx.stage.*'
./jfx-linux-lab --tests=test.robot.javafx.scene.RobotTest.testMouseClickPrimary

# A build without WebKit (without --full), leaving out the tests that need it
./jfx-linux-lab --source=$HOME/jfx --skip-webkit

# Arguments after -- go to Gradle
./jfx-linux-lab --headless -- -PUNSTABLE_TEST=true
```

### Other distributions and desktops

```sh
# Another distribution and desktop
./jfx-linux-lab --source=$HOME/jfx --distros=ubuntu:24.04 --desktops=kde --headless

# Linux Mint with Cinnamon, creating the container without asking
./jfx-linux-lab --source=$HOME/jfx --distros=mint:22.3 --desktops=cinnamon --headless --yes

# Several distributions and desktops, one after the other
./jfx-linux-lab --distros=fedora:44,ubuntu:24.04 --desktops=gnome,kde --headless

# The same at the same time, with one workspace and build per environment,
# up to 3 environments at a time (--parallel=N for another number)
./jfx-linux-lab --source=$HOME/jfx --distros=fedora:44,ubuntu:24.04 --desktops=gnome,kde --headless --parallel
```

See [Distributions and desktops](#distributions-and-desktops) for what each one supports.

### Manual tests

A manual test is a `.java` source or a `.jar`, anywhere on the host. It ends when you
close its window, or after `--timeout` seconds (30 by default with `--headless`).

```sh
# A test of the OpenJFX sources, on KDE
./jfx-linux-lab --desktops=kde --manual=$HOME/jfx/tests/manual/UI/WindowResizableTest.java

# Your own test, with JVM options and arguments for the test after --
./jfx-linux-lab --distros=ubuntu:24.04 --manual=/path/to/MyTest.jar --jvm-args=-Dprism.order=sw -- arg1

# With a JavaFX SDK of the host: no sources and no build needed
./jfx-linux-lab --distros=arch --desktops=kde --sdk=$HOME/javafx-sdk-25 --jdk-version=25 --manual=Hello.java

# With no window, for two minutes
./jfx-linux-lab --desktops=gnome --headless --timeout=120 --manual=Hello.java
```

### Sessions and monitors

```sh
# GNOME on Wayland (the tests run on its Xwayland), then on Xorg
./jfx-linux-lab --distros=ubuntu:24.04 --session=wayland --manual=Hello.java
./jfx-linux-lab --distros=ubuntu:24.04 --session=xorg --manual=Hello.java

# KDE on X11
./jfx-linux-lab --distros=fedora:44 --desktops=kde --session=x11 --manual=Hello.java

# GNOME and KDE, each on Wayland and on Xorg: four environments, such as
# ubuntu-24.04-gnome and ubuntu-24.04-gnome-xorg
./jfx-linux-lab --distros=ubuntu:24.04 --desktops=gnome,kde --sessions=wayland,xorg --headless

# One monitor of a given size and scale
./jfx-linux-lab --headless --size=1080p --scale=1.5 --manual=Hello.java

# Two monitors, side by side, each with its scale
./jfx-linux-lab --distros=fedora:44 --headless --monitors=4k@2,1080p@1.25 --manual=Hello.java

# How KWin scales X11 windows, such as JavaFX ones: apps (the default) or system
./jfx-linux-lab --desktops=kde --headless --monitors=1440p@1.25,1440p@1 --xwayland-scale=system --manual=Hello.java
```

### Labs

`manual/testlab` has a lab per area, each an application of its own with its tests, which
show OK, FAIL or SKIP. They need JDK 22 and JavaFX 27 or later.

| Name        | Lab                                                                         |
|-------------|-----------------------------------------------------------------------------|
| `robot`     | `javafx.scene.robot.Robot`: pointer, buttons, wheel, keyboard, pixels, capture |
| `windows`   | window styles, states, focus, modality, sizes, ownership, nested event loops, and the window bugs of the JBS on Linux |
| `screens`   | stages, popups, dialogs and menus on other monitors and scales              |
| `stage`     | a stage playground, without tests                                           |
| `dialogs`   | file choosers through the portal, alerts and dialogs                        |
| `dnd`       | drag and drop: every transfer mode and modifier, data formats, drag images, event order, windows, the pointer grab, and the Linux bugs of the JBS |
| `clipboard` | every format, with a second process and with `wl-copy` and `wl-paste`       |
| `render`    | shapes, paints, text, images, effects, snapshots and sRGB, and the rendering bugs of the JBS: arcs, culling, SubScene snapshots, emoji, huge glyphs, context menus, transparency |
| `3d`        | 3D on the screen and in snapshots                                           |
| `swing`     | SwingNode, JFXPanel and the clipboard between Swing and JavaFX              |
| `touch`     | touch points and gestures, by hand on a touch screen                       |
| `ime`       | input methods: composition, commit, cancel, focus changes, popups, table cells, the window of candidates, dead keys, and Chinese (Pinyin), Japanese, Korean and Arabic with IBus or fcitx5 (`--ime`) |
| `scale`     | the scale of the desktop, and the bugs of the JBS at scales other than 1: sizes, layout snapping, truncated labels, tool bars, @2x images |
| `crash`     | the bugs of the JBS that crashed JavaFX on Linux, each run in a process of its own, which fails on a fatal error, a signal or a hang |
| `a11y`      | accessible roles, names and states, for a screen reader                    |

`--tests` takes their names, or `labs` for all of them, instead of patterns of the system
tests. Each runs its tests and exits, one after the other in the same session, with its log
in `RUN/logs/ENV/lab-NAME.log`:

```sh
./jfx-linux-lab --distros=fedora:44 --headless --tests=dnd,stage,clipboard
./jfx-linux-lab --distros=fedora:44,ubuntu:24.04 --desktops=gnome,kde --headless --tests=labs
```

### Test lab

All the labs in one window, a tab per lab.

```sh
# Interactive
./jfx-linux-lab --distros=fedora:44 --testlab

# Run the tests at startup and exit with their status
./jfx-linux-lab --distros=fedora:44 --testlab --headless

# Only some labs
./jfx-linux-lab --distros=fedora:44 --testlab --headless --jvm-args=-Dtests.labs=robot,windows

# Send the input through libei instead of the Robot of JavaFX (Wayland only)
./jfx-linux-lab --distros=fedora:44 --testlab --robot=libei
```

### Input methods

`--ime` runs each desktop with an input method framework, `none`, `ibus` or `fcitx5`, each an
environment of its own (`DISTRO-RELEASE-DESKTOP-ibus`). The session starts its daemon, with the
engines of Chinese (Pinyin), Japanese (Anthy or Mozc), Korean (Hangul) and Arabic, and the tests
get `GTK_IM_MODULE` and `XMODIFIERS`. The `ime` lab composes with the input method of GTK or of
the framework, and switches its engines itself:

```sh
./jfx-linux-lab --distros=fedora:44,ubuntu:24.04 --headless --tests=ime --ime=none,ibus,fcitx5
```

### Debugging

```sh
# The glass log: rebuilds the natives as DebugNative, and goes to gradle.log or manual.log
./jfx-linux-lab --source=$HOME/jfx --log-categories=focus,state --manual=Hello.java

# What the robot does with the tokens of the portals
./jfx-linux-lab --tests='test.robot.javafx.scene.*' --jvm-args=-Djavafx.robot.screenshotDebug=true
```

Log categories: `all`, `dialog`, `input`, `lifecycle`, `state`, `focus`, `position`
and `size`.

### JDK-8354943

`manual/JDK8354943Test.sh` runs the tests of the bugs that JDK-8354943 should fix, each
on the environments of its report. Nothing is copied or built unless `--build` or
`--clean` is given. Without them, it uses `DIR/build/sdk` with `--source=DIR`, the SDK of
`--sdk`, or else the builds of the workspaces of `mint:22.3` and `ubuntu:24.04`. A build
made on a newer distribution may not load in those containers: it then stops and says so.

```sh
manual/JDK8354943Test.sh --list                                 # print the commands
manual/JDK8354943Test.sh --headless                             # run them all
manual/JDK8354943Test.sh --headless --session=xorg              # only on Xorg
manual/JDK8354943Test.sh --headless --source=$HOME/jfx           # run the build of these sources
manual/JDK8354943Test.sh --headless --source=$HOME/jfx --build   # copy and build them first
manual/JDK8354943Test.sh --sdk=DIR --headless JDK-8353556 JDK-8316425
```

## Distributions and desktops

| Distribution | `--distros`                     | GNOME | KDE | KDE on X11 | Cinnamon |
|--------------|---------------------------------|-------|-----|------------|----------|
| Fedora       | `fedora:N`, `fedora:rawhide`    | yes   | yes | yes        | yes      |
| Ubuntu       | `ubuntu:YY.MM`                  | yes   | yes | yes        | yes      |
| Arch         | `arch`                          | yes   | yes | no         | yes      |
| RHEL         | `rhel:X.Y` (subscribed host)    | yes   | no  | no         | no       |
| Linux Mint   | `mint:X.Y` (21–21.3, 22–22.3)   | yes   | yes | yes        | yes      |

Toolbox has no Mint image: `mint:X.Y` is the Ubuntu it is based on, plus the
repository of Mint. KDE on X11 is not available from Plasma 6.8 on (Arch, Fedora 45).

`--sessions` chooses the kinds of session, separated by commas (`--session` is the
same). Each desktop runs in each of them, as an environment of its own: the default
session of the desktop keeps the plain name, such as `fedora-44-gnome`, and the others
get `-x11` or `-xorg`, such as `fedora-44-gnome-xorg`. A desktop without that kind
shows as `SKIP`. With `--parallel`, each of these environments has a workspace of its
own, which `--source` builds.

| `--sessions` | The tests run on                                     | Desktops                       |
|-------------|------------------------------------------------------|--------------------------------|
| `wayland`   | Xwayland of a nested compositor (default for GNOME and KDE) | GNOME, KDE              |
| `xorg`      | Xorg, shown through VNC unless `--headless`          | GNOME before 49, KDE, Cinnamon |
| `x11`       | Xephyr in a window with one monitor, otherwise Xorg (default for Cinnamon) | GNOME before 49, KDE, Cinnamon |

Monitors have some limits. In a window, the nested desktop takes the scale of your
desktop, so exact sizes and scales need `--headless`.

* **GNOME**: GNOME 49 and 50 show only one monitor in a window, of the size of the viewer.
* **KDE on Wayland**: all the outputs get the size of the first monitor, each with its
  own scale.
* **X11**: one scale for all the monitors, the one of the first.

## Results

Each run gets its own folder, `results/YYYY-MM-DD_HH-MM-SS`, or the same under
`--results`. Old runs are never removed. An environment is a distribution and a desktop,
such as `fedora-44-gnome`.

| Path                     | What                                                 |
|--------------------------|------------------------------------------------------|
| `reports/index.html`     | the outcome of every environment, with links         |
| `reports/ENV/`           | the HTML report of the tests                         |
| `logs/ENV/`              | the logs of Gradle, the compositor and the manual test |
| `logs/ENV/tests/`        | a log per test class                                 |
| `logs/ENV/junit/`        | the JUnit reports                                    |
| `logs/DISTRO-RELEASE/build.log` | the build (`logs/ENV/build.log` with `--parallel`) |

While the system tests run, a terminal shows a progress bar for each environment, from
the copy and the build to the tests, with how many tests passed, failed and were
skipped, and a total. With `--parallel`, the output has only the bars:

```
⠹ ubuntu-26.04-gnome ████▏░░░░░░░░░░░░░░░  20% 61/302 ✓540 ✗2 ⊘11 41m10s left  …javafx.stage.SizeToSceneTest: SUCCESS
⠹ ubuntu-26.04-kde   ██▌░░░░░░░░░░░░░░░░░  12% 37/302 ✓301 ✗0 ⊘4 52m33s left  …javafx.scene.RobotTest: SUCCESS
  0/2 done  ✓841 ✗2 ⊘15  8m03s
```

An environment with no test for 3 minutes shows `⚠` and for how long. The bars use plain
characters outside UTF-8, and no colors with `NO_COLOR`. The total of classes and the time
left are estimates, from the sources. When the output is not a terminal, each test class
prints this as a `PROGRESS` line.

A summary is printed at the end, or when the run is interrupted. The exit status is 1
when any environment fails.

## Good to know

* All the system tests take about an hour per environment, plus the first build of
  each workspace. Use `--tests` to run fewer.
* A suspend of the machine pauses the tests until it wakes up. For a long run, `--inhibit`
  keeps it from sleeping or going idle while the run lasts (`systemd-inhibit`).
* Use `--headless` with `--parallel`, or each compositor opens a window. It also means
  that the focus on your desktop does not matter.
* After changing the sources, give `--source` again to copy and rebuild them.
* On Wayland, the robot goes through the portals of the compositor, and `lib/approve.py`
  answers their permission dialogs in the nested desktop. The robot keeps the tokens of
  the portals in a home of each distribution and desktop, `~/.cache/jfx-linux-lab/home`, also
  for the manual tests, so one run at a time uses an environment: another run that asks
  for it at the same time skips it.
* A test stuck in native code or in a deadlock fails at its JUnit timeout and the next
  class runs: the tests run in `SEPARATE_THREAD` timeout mode. The timeout is 60 s per
  test, or that of `--test-timeout` (`--test-timeout=5m`); the tests with a `@Timeout` of
  their own keep it.
* Ctrl-C ends the nested sessions and the builds in the containers.

Run `./jfx-linux-lab --help` for all the options.

## License

GPL version 2 with the Classpath exception, as OpenJFX: see [LICENSE](LICENSE).
