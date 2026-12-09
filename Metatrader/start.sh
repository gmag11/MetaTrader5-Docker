#!/bin/bash

# Configuration variables
mt5file='/config/.wine/drive_c/Program Files/MetaTrader 5/terminal64.exe'
WINEPREFIX='/config/.wine'
WINEDEBUG='-all'
wine_executable="wine"
# The official MetaQuotes package; 5.0.36 (2021) times out on IPC with current terminals.
metatrader_version="5.0.6231"
# mt5linux 1.x replaced the Wine-side Python server with a prebuilt mt5server.exe and
# moved to RPyC 6, and its Linux package does not import on Python 3.11. Both sides
# stay on the 0.1.9 protocol: the same mt5linux and RPyC versions in Wine and Linux.
mt5linux_version="0.1.9"
rpyc_version="5.0.1"
plumbum_version="1.7.0"
mt5server_port="8001"
MT5_CMD_OPTIONS="${MT5_CMD_OPTIONS:-}"
mono_url="https://dl.winehq.org/wine/wine-mono/10.3.0/wine-mono-10.3.0-x86.msi"
# 64-bit Python: terminal64.exe only talks to a 64-bit MetaTrader5 library, and the
# official package publishes current versions for win_amd64 only.
python_url="https://www.python.org/ftp/python/3.9.13/python-3.9.13-amd64.exe"
mt5setup_url="https://download.mql5.com/cdn/web/metaquotes.software.corp/mt5/mt5setup.exe"
# MetaTrader draws the MQL5.community login, the Market and other web panels with
# Microsoft Edge WebView2. Without the runtime those windows stay invisible and block
# the terminal. This is Microsoft's official standalone x64 installer.
INSTALL_WEBVIEW2="${INSTALL_WEBVIEW2:-true}"
webview2_url="https://go.microsoft.com/fwlink/?linkid=2124701"
webview2_dir="/config/.wine/drive_c/Program Files (x86)/Microsoft/EdgeWebView/Application"
# Wine has no usable GPU compositing for WebView2: the default GPU process aborts and the
# panels stay transparent. Software rendering through SwiftShader makes them usable.
WEBVIEW2_ARGS="${WEBVIEW2_ARGS:---no-sandbox --use-angle=swiftshader --use-gl=angle --enable-unsafe-swiftshader --in-process-gpu --disable-direct-composition}"

# Function to display a graphical message
show_message() {
    echo $1
}

# Function to check if a dependency is installed
check_dependency() {
    if ! command -v $1 &> /dev/null; then
        echo "$1 is not installed. Please install it to continue."
        exit 1
    fi
}

# Function to check if a Python package is installed at an exact version: $1 name, $2 version
is_python_package_installed() {
    [ "$(python3 -m pip show "$1" 2>/dev/null | awk '/^Version:/ {print $2}')" = "$2" ]
}

# Function to check if a Python package is installed in Wine at an exact version
is_wine_python_package_installed() {
    [ "$($wine_executable python -m pip show "$1" 2>/dev/null | tr -d '\r' | awk '/^Version:/ {print $2}')" = "$2" ]
}

# Check for necessary dependencies
check_dependency "curl"
check_dependency "$wine_executable"

# Create the Wine prefix first: on an empty /config volume drive_c does not exist yet,
# and the Mono download below would have nowhere to go.
if [ ! -d "$WINEPREFIX/drive_c" ]; then
    show_message "[0/7] Creating the Wine prefix..."
    WINEDLLOVERRIDES="mscoree=d" wineboot --init
    wineserver -w
fi

# Install Mono if not present
if [ ! -e "/config/.wine/drive_c/windows/mono" ]; then
    show_message "[1/7] Downloading and installing Mono..."
    curl -L -o /tmp/mono.msi $mono_url
    WINEDLLOVERRIDES=mscoree=d $wine_executable msiexec /i /tmp/mono.msi /qn
    rm -f /tmp/mono.msi
    show_message "[1/7] Mono installed."
else
    show_message "[1/7] Mono is already installed."
fi

# Check if MetaTrader 5 is already installed
if [ -e "$mt5file" ]; then
    show_message "[2/7] File $mt5file already exists."
else
    show_message "[2/7] File $mt5file is not installed. Installing..."

    # Set Windows 10 mode in Wine and download and install MT5
    $wine_executable reg add "HKEY_CURRENT_USER\\Software\\Wine" /v Version /t REG_SZ /d "win10" /f
    show_message "[3/7] Downloading MT5 installer..."
    curl -o /config/.wine/drive_c/mt5setup.exe $mt5setup_url
    show_message "[3/7] Installing MetaTrader 5..."
    $wine_executable "/config/.wine/drive_c/mt5setup.exe" "/auto" &
    wait
    rm -f /config/.wine/drive_c/mt5setup.exe
fi

# Install the WebView2 runtime used by the MQL5.community login and the Market
if [ "$INSTALL_WEBVIEW2" = "true" ]; then
    if [ ! -d "$webview2_dir" ]; then
        show_message "[3/7] Downloading and installing the Microsoft Edge WebView2 runtime..."
        if curl -fL -o /tmp/webview2-installer.exe "$webview2_url"; then
            $wine_executable /tmp/webview2-installer.exe /silent /install
            show_message "[3/7] WebView2 runtime installed."
        else
            show_message "[3/7] WebView2 download failed; the community login and Market will not work."
        fi
        rm -f /tmp/webview2-installer.exe
    else
        show_message "[3/7] WebView2 runtime is already installed."
    fi
    # Browser arguments for WebView2 instances created by the terminal (official WebView2 policy)
    $wine_executable reg add "HKEY_CURRENT_USER\\Software\\Policies\\Microsoft\\Edge\\WebView2\\AdditionalBrowserArguments" \
        /v terminal64.exe /t REG_SZ /d "$WEBVIEW2_ARGS" /f >/dev/null 2>&1
fi

# Recheck if MetaTrader 5 is installed
if [ -e "$mt5file" ]; then
    show_message "[4/7] File $mt5file is installed. Running MT5..."
    $wine_executable "$mt5file" $MT5_CMD_OPTIONS &
else
    show_message "[4/7] File $mt5file is not installed. MT5 cannot be run."
fi


# Install Python in Wine if not present, or replace a 32-bit one from an older image
wine_python_bits=$($wine_executable python -c "import struct; print(struct.calcsize('P') * 8)" 2>/dev/null | tr -d '\r')
if [ "$wine_python_bits" = "32" ]; then
    show_message "[5/7] Removing the 32-bit Python from Wine..."
    rm -rf "$WINEPREFIX/drive_c/Program Files (x86)/Python39-32"
fi
if [ "$wine_python_bits" != "64" ]; then
    show_message "[5/7] Installing Python in Wine..."
    curl -L $python_url -o /tmp/python-installer.exe
    $wine_executable /tmp/python-installer.exe /quiet InstallAllUsers=1 PrependPath=1
    rm /tmp/python-installer.exe
    show_message "[5/7] Python installed in Wine."
else
    show_message "[5/7] Python is already installed in Wine."
fi

# Upgrade pip and install required packages
show_message "[6/7] Installing Python libraries"
$wine_executable python -m pip install --upgrade --no-cache-dir pip
# Install MetaTrader5 library in Windows if not installed
show_message "[6/7] Installing MetaTrader5 library in Windows"
if ! is_wine_python_package_installed "MetaTrader5" "$metatrader_version"; then
    $wine_executable python -m pip install --no-cache-dir MetaTrader5==$metatrader_version
fi
# Install mt5linux library in Windows if not installed
show_message "[6/7] Checking and installing mt5linux library in Windows if necessary"
if ! is_wine_python_package_installed "mt5linux" "$mt5linux_version"; then
    $wine_executable python -m pip install --no-cache-dir "mt5linux==$mt5linux_version" "rpyc==$rpyc_version"
fi

# Install python-dateutil if needed (datetime is built-in, but dateutil adds features)
if ! $wine_executable python -m pip show python-dateutil >/dev/null 2>&1; then
    show_message "[6/7] Installing python-dateutil library in Windows"
    $wine_executable python -m pip install --no-cache-dir python-dateutil
fi

# Install mt5linux library in Linux if not installed
show_message "[6/7] Checking and installing mt5linux library in Linux if necessary"
if ! is_python_package_installed "mt5linux" "$mt5linux_version" || ! is_python_package_installed "rpyc" "$rpyc_version"; then
    pip install --break-system-packages --no-cache-dir --no-deps "mt5linux==$mt5linux_version" && \
    pip install --break-system-packages --no-cache-dir "rpyc==$rpyc_version" "plumbum==$plumbum_version" numpy
fi

# Install pyxdg library in Linux if not installed
show_message "[6/7] Checking and installing pyxdg library in Linux if necessary"
if ! python3 -m pip show pyxdg >/dev/null 2>&1; then
    pip install --break-system-packages --no-cache-dir pyxdg
fi

# Start the MT5 server on Linux
show_message "[7/7] Starting the mt5linux server..."
python3 -m mt5linux --host 0.0.0.0 -p $mt5server_port -w $wine_executable python.exe &

# Give the server some time to start
sleep 5

# Check if the server is running
if ss -tuln | grep ":$mt5server_port" > /dev/null; then
    show_message "[7/7] The mt5linux server is running on port $mt5server_port."
else
    show_message "[7/7] Failed to start the mt5linux server on port $mt5server_port."
fi
