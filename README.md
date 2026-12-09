# MetaTrader5 Docker Image

This project provides a Docker image for running MetaTrader5 with remote access via VNC, based on the [KasmVNC](https://github.com/kasmtech/KasmVNC) project and [KasmVNC Base Image from LinuxServer](https://github.com/linuxserver/docker-baseimage-kasmvnc).

## Features

- Run MetaTrader5 in an isolated environment.
- Remote access to MetaTrader5 interface via an integrated VNC client accessible through a web browser.
- Built on the reliable and secure [KasmVNC](https://github.com/kasmtech/KasmVNC) project.
- RPyC server for remote access to Python MetaTrader Library from Windows or Linux using <https://github.com/lucas-campagna/mt5linux>

![MetaTrader5 running inside container and controlled through web browser](https://imgur.com/v6Hm9pa.png)

----------

**NOTICE:**
Due to some compatibility issued, version 2 has switched its base from Alpine to Debian Linux. This and adding Python environment makes that container size is considerably bigger from about 600 MB to 4 GB.

If you just need to run Metatrader for running your MQL5 programs without any Python programming I recommend to go on using version 1.0. MetaTrader program is updated independently from image so you will always have latest MT5 version.

----------

## Requirements

- Docker installed on your machine.
- Only intelx86/amd64 host is supported

## Usage from repository

1. Clone this repository:

```bash
git clone https://github.com/gmag11/MetaTrader5-Docker-Image
cd MetaTrader5-Docker-Image
```

2. Build the Docker image:

```bash
docker build -t mt5 .
```

3. Run the Docker image:

```bash
docker run -d -p 3000:3000 -p 8001:8001 -v config:/config mt5
```

Now you can access MetaTrader5 via a web browser at localhost:3000.

On first run it may take a few minutes to get everything installed and running. Normally it takes less than 5 minutes. You don't need to do anything. All installation process is automatic and you should end up with MetaTrader5 running in your web session.

## Usage with docker compose with image form Docker Registry (preferred way)

1. Create a folder in a path where you have permission. For instance in your home.

```bash
mkdir MT5
cd MT5
```

2. Create `docker-compose.yaml` file.

```bash
nano docker-compose.yaml
```

Use this content filling user and password with your own data.

```yaml
version: '3'

services:
  mt5:
    image: gmag11/metatrader5_vnc
    container_name: mt5
    volumes:
      - ./config:/config
    ports:
      - 3000:3000
      - 8001:8001
    environment:
      - CUSTOM_USER=<Choose a user>
      - PASSWORD=<Choose a secure password>
```

**Notice**: If you do not need to do remote python programming you can get a much smaller installation changing this line:

```yaml
image: gmag11/metatrader5_vnc
```

by this one

```yaml
image: gmag11/metatrader5_vnc:1.1
```

----------

**Notice**: Due to Windows permission management, if you are using windows use Docker managed volume instead of bind mount. Use this compose file instead:

```yaml
version: '3'
services:
  mt5:
    image: gmag11/metatrader5_vnc
    container_name: mt5
    volumes:
      - mt5_config:/config
    ports:
      - 3000:3000
      - 8001:8001
    environment:
      - CUSTOM_USER=<Choose a user>
      - PASSWORD=<Choose a secure password>

volumes:
  mt5_config:
```

----------

1. Start the container

```bash
docker compose up -d
```

In some systems `docker compose` command does not exists. Try to use `docker-compose up -d` instead.

4. Connect to web interface

Start your browser pointing `http://<your ip address>:3000`

On first run it may take a few minutes to get everything installed and running. Normally it takes less than 5 minutes. You don't need to do anything. All installation process is automatic and you should end up with MetaTrader5 running in your web session.

## Where to place MQ5 and EX5 files

In the case you want to run your own MQL5 bots inside the container you can find MQL5 folder structure in

```bash
config/.wine/drive_c/Program Files/MetaTrader 5/MQL5
```

All files that you place there can be accessed from your MetaTrader container without the need to restart anything.

You can access MetaEditor program clicking in `IDE` button in MetaTrader5 interface.

**Notice**: If you will run MQL5 only bots (without Python) you can run perfectly with gmag11/metatrader5_vnc:1.0 image as pointed before. Remember that **image version is not stuck to a specific MetaTrader 5 version**.

**Metatrader will always be updated automatically to latest version as it does when it is nativelly installed in Windows.**

## Python programming

You need to install [mt5linux library](https://github.com/lucas-campagna/mt5linux) in your Python host. It may be in any OS, not only Linux.

The server inside the container runs mt5linux 0.1.9 over RPyC 5.0.1, and the client must use the same versions: mt5linux 1.x changed its protocol (RPyC 6 and a separate server executable) and does not talk to this image.

```bash
pip install --no-deps mt5linux==0.1.9
pip install rpyc==5.0.1 plumbum==1.7.0 numpy
```

**Before the first `initialize()`, open or select an account in the web interface.** On its first start MetaTrader 5 shows the "Select a company to open an account with" wizard. While that dialog is open the terminal does not answer the Python library, and `initialize()` fails after a while with `(-10005, 'IPC timeout')`. Finish the wizard (a demo account is enough) or close it, then call `initialize()` again; the terminal remembers the account on later starts.

This is a simple snippet to run your Python script fron any host

```python
from mt5linux import MetaTrader5
mt5 = MetaTrader5(host='host running docker container',port=8001)
mt5.initialize()
print(mt5.version())
```

Output should be something like this:

```python
(mt5linux) linux:~/$ python3
Python 3.10.13 (main, Dec 26 2023, 20:21:41) [GCC 13.2.0] on linux
Type "help", "copyright", "credits" or "license" for more information.
>>> from mt5linux import MetaTrader5
>>> mt5 = MetaTrader5(host='192.168.1.10',port=8001)
>>> mt5.initialize()
True
>>> print(mt5.version())
(500, 4120, '22 Dec 2023')
>>>
```

### Troubleshooting

- `initialize()` returns `(-10005, 'IPC timeout')`: a modal dialog is open in the terminal, usually the first-run account wizard described above. Open the web interface, finish or close it, and try again.
- The installer stops with "A debugger has been found running in your system": the image was built with Wine 11.0 (`winehq-stable`), which trips MetaTrader's anti-debugger check. The Dockerfile installs a pinned Wine development release instead (`WINE_BRANCH` and `WINE_VERSION` build arguments).
- The MQL5.community login or the Market opens an invisible window that blocks the terminal: MetaTrader draws these panels with Microsoft Edge WebView2. See [MQL5.community login and Market](#mql5community-login-and-market).

### MQL5.community login and Market

MetaTrader 5 shows the MQL5.community login, the Market and other web panels with Microsoft Edge WebView2. On the first start the container sets up an official Microsoft WebView2 runtime in the Wine prefix. It is kept in the `/config` volume, so later starts skip the download.

Under Wine these panels render in software and are not stable: some windows may stay grey, fail to repaint or not work at all. Even so, you can log in with your MQL5.community account, and Python control through port 8001 is not affected. If a panel stays blank, close it or restart the container, because the terminal does not start WebView2 again in the same session after a failure.

Two runtimes are available through `WEBVIEW2_RUNTIME`:

- `fixed` (default): WebView2 109.0.1518.140, the official package from the [Microsoft Update Catalog](https://www.catalog.update.microsoft.com/Search.aspx?q=Edge-WebView2%20109), checked against its SHA-256 and unpacked to `C:\WebView2_109` (about 150 MB download). It runs in Windows 7 mode, where it crashes less and renders best under Wine. **It is frozen and receives no security updates.**
- `evergreen`: the current runtime from Microsoft's standalone installer (about 300 MB download). It receives updates but renders worse under Wine.

| Variable | Default | Purpose |
| --- | --- | --- |
| `INSTALL_WEBVIEW2` | `true` | Set to `false` to skip WebView2. The community login and the Market will not work. |
| `WEBVIEW2_RUNTIME` | `fixed` | `fixed` (109, frozen) or `evergreen` (current, updated). Both can be installed side by side; the variable picks the one the terminal uses. |
| `WEBVIEW2_ARGS` | `--no-sandbox --use-angle=swiftshader --use-gl=angle --enable-unsafe-swiftshader --in-process-gpu --disable-direct-composition` | Browser arguments for the terminal's WebView2 panels, written on every start to the official WebView2 policy key `AdditionalBrowserArguments`. |

## Configuration

The port configuration can be adjusted as per the instructions in the KasmVNC repository.

### MetaTrader 5 Command Line Options

You can pass command line options to MetaTrader 5 using the `MT5_CMD_OPTIONS` environment variable. This is useful for custom configurations, tester modes, or other MetaTrader command line parameters.

Example using docker-compose:

```yaml
version: '3'
services:
  mt5:
    image: gmag11/metatrader5_vnc
    container_name: mt5
    volumes:
      - mt5_config:/config
    ports:
      - 3000:3000
      - 8001:8001
    environment:
      - CUSTOM_USER=<Choose a user>
      - PASSWORD=<Choose a secure password>
      - MT5_CMD_OPTIONS=/config:C:\\customized_for_tester_etc.ini

volumes:
  mt5_config:
```

Example using docker run:

```bash
docker run -d -p 3000:3000 -p 8001:8001 \
  -e MT5_CMD_OPTIONS="/config:C:\\customized_for_tester_etc.ini" \
  -v mt5_config:/config \
  gmag11/metatrader5_vnc
```

Common MetaTrader 5 command line options:

- `/config:<path>` - Use a specific configuration file
- `/login:<account>` - Automatically login to specified account

For a complete list of available options, refer to the [MetaTrader 5 documentation](https://www.metatrader5.com/en/terminal/help/start_advanced/start).

## Contributions

Feel free to contribute to this project. All contributions are welcome. Open an issue or create a pull request.

## License

This project is licensed under the terms of the [MIT license](https://opensource.org/license/mit/).

The [**KasmVNC**](https://github.com/kasmtech/KasmVNC) project is licensed under the [GNU General Public License v2.0 (GPLv2)](https://www.gnu.org/licenses/old-licenses/gpl-2.0.en.html). You can check the license details of KasmVNC [here](https://github.com/kasmtech/KasmVNC/blob/master/LICENSE.TXT).

[**KasmVNC Base Image from LinuxServer**](https://github.com/linuxserver/docker-baseimage-kasmvnc) is licensed unther the GNU General Public License v3.0 (GPLv3). License is available [here](https://github.com/linuxserver/docker-baseimage-kasmvnc/blob/master/LICENSE)

Please ensure to comply with the terms and conditions of the licenses while using or modifying this project.

## Acknowledgments

Acknowledgments to the [KasmVNC](https://github.com/kasmtech/KasmVNC) project, [KasmVNC Base Image from LinuxServer](https://github.com/linuxserver/docker-baseimage-kasmvnc/tree/master), [mt5linux library](https://github.com/lucas-campagna/mt5linux)  and any other project or individual that contributed to the realization of this project.
