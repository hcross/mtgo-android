#!/bin/bash
# ============================================================
# Download MTGO files from the official CDN
# ============================================================
# This script downloads all MTGO binaries directly from the
# Daybreak Games patch server, bypassing the ClickOnce installer
# (which requires .NET on Windows).
#
# Run this inside the VM or Docker container where Wine is set up.
# ============================================================
set -e

# MTGO version — update this when a new version is released.
# Find the latest version at:
#   https://mtgo.patch.daybreakgames.com/patch/mtg/live/client/
MTGO_VERSION="3.4.155.4652.20260303090039"
BASE_URL="https://mtgo.patch.daybreakgames.com/patch/mtg/live/client/$MTGO_VERSION"

# Destination directory (Wine C: drive)
MTGO_DIR="${WINEPREFIX:-$HOME/.wine}/drive_c/Program Files (x86)/MTGO"
mkdir -p "$MTGO_DIR"

# All files that make up MTGO
FILES=(
    MTGO.exe
    AdminScene.dll
    Card.dll
    CardManager.dll
    Chat.dll
    CollectionAndDeckEditorScene.dll
    CommunityToolkit.Mvvm.dll
    Core.dll
    DraftScene.dll
    DuelScene.dll
    EntityFramework.dll
    EntityFramework.SqlServer.dll
    FieldValidation.dll
    FlsClient.dll
    Frames.Framework.dll
    Frames.Framework.Database.dll
    Frames.Framework.Wpf.dll
    GameDetails.dll
    HelpScene.dll
    HomeScene.dll
    LoginScene.dll
    Message.dll
    Microsoft.Bcl.AsyncInterfaces.dll
    Microsoft.Extensions.Configuration.dll
    Microsoft.Extensions.Configuration.Abstractions.dll
    Microsoft.Extensions.Configuration.Binder.dll
    Microsoft.Extensions.DependencyInjection.dll
    Microsoft.Extensions.DependencyInjection.Abstractions.dll
    Microsoft.Extensions.Logging.dll
    Microsoft.Extensions.Logging.Abstractions.dll
    Microsoft.Extensions.Options.dll
    Microsoft.Extensions.Options.ConfigurationExtensions.dll
    Microsoft.Extensions.Primitives.dll
    Microsoft.Win32.Registry.dll
    Microsoft.WindowsAPICodePack.dll
    Microsoft.WindowsAPICodePack.Shell.dll
    Microsoft.Xaml.Behaviors.dll
    Mtgo.Shared.Common.dll
    Mtgo.Shared.Configuration.dll
    Mtgo.Shared.EntityFramework.dll
    Mtgo.Shared.Logging.dll
    Mtgo.Shared.Parser.Attributes.dll
    Mtgo.Shared.Wpf.dll
    Mtgo.Shared.Wpf.Abstractions.dll
    Mtgo.Shared.Wpf.Mvvm.dll
    Mtgo.Shared.Wpf.Mvvm.Abstractions.dll
    MTGOEnumStruct.dll
    MTGOMessage.dll
    MTGOValidation.dll
    NAudio.Core.dll
    NAudio.Wasapi.dll
    NAudio.WinMM.dll
    p4api.net.dll
    PerforceLib.dll
    PlayScene.dll
    RuleBasedValidation.dll
    Serilog.dll
    Serilog.Extensions.Logging.dll
    Serilog.Sinks.Console.dll
    Serilog.Sinks.Debug.dll
    Serilog.Sinks.File.dll
    SettingsScene.dll
    ShaderEffects.dll
    SharedResources.dll
    ShopResources.dll
    SQLite.CodeFirst.dll
    StoreScene.dll
    System.Buffers.dll
    System.ComponentModel.Annotations.dll
    System.Data.SQLite.dll
    System.Data.SQLite.EF6.dll
    System.Data.SQLite.Linq.dll
    System.Diagnostics.DiagnosticSource.dll
    System.IO.Pipelines.dll
    System.Memory.dll
    System.Numerics.Vectors.dll
    System.Runtime.CompilerServices.Unsafe.dll
    System.Text.Encodings.Web.dll
    System.Text.Json.dll
    System.Threading.Channels.dll
    System.Threading.Tasks.Extensions.dll
    System.Windows.Interactivity.dll
    Telerik.Windows.Controls.dll
    Telerik.Windows.Controls.Docking.dll
    Telerik.Windows.Controls.Navigation.dll
    Telerik.Windows.Data.dll
    ThemeResources.dll
    TradeScene.dll
    WotC.Common.dll
    WotC.Common.Client.dll
    WotC.MtGO.Client.Common.dll
    WotC.MtGO.Client.Common.Collections.dll
    WotC.MtGO.Client.Common.Diagnostics.dll
    WotC.MtGO.Client.Model.Admin.dll
    WotC.MtGO.Client.Model.Chat.dll
    WotC.MtGO.Client.Model.Core.dll
    WotC.MtGO.Client.Model.Data.dll
    WotC.MtGO.Client.Model.Help.dll
    WotC.MtGO.Client.Model.Home.dll
    WotC.MtGO.Client.Model.Play.dll
    WotC.MtGO.Client.Model.Reference.dll
    WotC.MtGO.Client.Model.Session.dll
    WotC.MtGO.Client.Model.Settings.dll
    WotC.MtGO.Client.Model.Store.dll
    WotC.MtGO.Client.Model.Trade.dll
    Xceed.Wpf.Toolkit.dll
)

TOTAL=${#FILES[@]}
COUNT=0
FAILED=0

echo "=== Downloading MTGO v${MTGO_VERSION} ==="
echo "    ${TOTAL} files to download"
echo "    Destination: $MTGO_DIR"
echo ""

for f in "${FILES[@]}"; do
    COUNT=$((COUNT + 1))

    if [ -f "$MTGO_DIR/$f" ]; then
        echo "[$COUNT/$TOTAL] SKIP $f (exists)"
        continue
    fi

    printf "[$COUNT/$TOTAL] %s... " "$f"
    if curl -fsSL -o "$MTGO_DIR/$f" "$BASE_URL/$f" 2>/dev/null; then
        SIZE=$(stat -c%s "$MTGO_DIR/$f" 2>/dev/null || echo "?")
        echo "OK ($SIZE bytes)"
    else
        echo "FAILED"
        FAILED=$((FAILED + 1))
        rm -f "$MTGO_DIR/$f"
    fi
done

echo ""
echo "=== Done: $((COUNT - FAILED))/$TOTAL downloaded, $FAILED failed ==="

# Create backup of original MTGO.exe for patching
if [ -f "$MTGO_DIR/MTGO.exe" ] && [ ! -f "$MTGO_DIR/MTGO.exe.bak" ]; then
    cp "$MTGO_DIR/MTGO.exe" "$MTGO_DIR/MTGO.exe.bak"
    echo "Backup created: MTGO.exe.bak"
fi
