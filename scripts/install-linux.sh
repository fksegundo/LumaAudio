#!/usr/bin/env bash
set -euo pipefail

REPO="fksegundo/LumaAudio"
INSTALL_DIR="${HOME}/.local/bin"
APPIMAGE_PATH="${INSTALL_DIR}/LumaAudio.AppImage"
ICON_DIR="${HOME}/.local/share/icons/hicolor/scalable/apps"
ICON_NAME="com.lumaaudio.luma_audio"
ICON_PATH="${ICON_DIR}/${ICON_NAME}.svg"
DESKTOP_DIR="${HOME}/.local/share/applications"
DESKTOP_FILE="${DESKTOP_DIR}/${ICON_NAME}.desktop"

echo "🎵 LumaAudio Linux Installer"
echo "Fetching latest release from GitHub (${REPO})..."

RELEASE_JSON="$(curl -fsSL "https://api.github.com/repos/${REPO}/releases/latest")"
DOWNLOAD_URL="$(printf '%s' "${RELEASE_JSON}" | grep -oE 'https://[^"]+-linux-x64\.AppImage' | head -n 1 || true)"

if [ -z "${DOWNLOAD_URL}" ]; then
  echo "❌ Could not find a Linux x64 AppImage in the latest release yet."
  echo "   Visit https://github.com/${REPO}/releases to download manually."
  exit 1
fi

mkdir -p "${INSTALL_DIR}" "${ICON_DIR}" "${DESKTOP_DIR}"

echo "⬇️  Downloading ${DOWNLOAD_URL}..."
TMP_FILE="${APPIMAGE_PATH}.part"
curl -fL --progress-bar "${DOWNLOAD_URL}" -o "${TMP_FILE}"
chmod +x "${TMP_FILE}"
mv -f "${TMP_FILE}" "${APPIMAGE_PATH}"

cat <<'EOF' > "${ICON_PATH}"
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256">
  <circle cx="128" cy="128" r="120" fill="#06070A" stroke="#00E5FF" stroke-width="12"/>
  <path d="M72 156V100M100 176V80M128 164V92M156 184V72M184 148V108" stroke="#00E5FF" stroke-width="18" stroke-linecap="round"/>
</svg>
EOF

cat <<EOF > "${DESKTOP_FILE}"
[Desktop Entry]
Type=Application
Name=LumaAudio
Comment=Independent open-source music player
Exec=${APPIMAGE_PATH} %U
Icon=${ICON_NAME}
Categories=AudioVideo;Audio;Player;
StartupWMClass=com.lumaaudio.luma_audio
Terminal=false
EOF

if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "${DESKTOP_DIR}" 2>/dev/null || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -f -t "${HOME}/.local/share/icons/hicolor" 2>/dev/null || true
fi

echo ""
echo "✅ LumaAudio installed successfully!"
echo "   Binary:   ${APPIMAGE_PATH}"
echo "   Launcher: ${DESKTOP_FILE} (now available in KDE / GNOME menus)"
echo ""
echo "Run 'LumaAudio.AppImage' or open LumaAudio from your application menu."
