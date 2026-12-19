#!/bin/sh
# OpenCode Mobile / Remote pairing shortcut.
# Prints a public OpenTunnel pairing link + QR code (valid 5 minutes, one-time).
export HOME=/home/astro
export PATH="/usr/local/bin:$PATH"
export TERM=xterm-256color

echo "================================================"
echo "  OpenCode Mobile / Remote Pairing"
echo "================================================"
echo
echo "Creating a secure remote pairing link (can take up to a minute)..."
echo
if ! /usr/local/bin/opencode pair --remote --yes; then
    echo
    echo "Remote pairing failed (network issue?). Showing a local pairing link:"
    /usr/local/bin/opencode pair || true
fi
echo
echo "------------------------------------------------"
echo "Scan the QR with the OpenCode mobile app, or open the link"
echo "in your phone browser. The link works once and expires in 5 minutes."
echo "Run this shortcut again whenever you need a new link."
echo "------------------------------------------------"
printf "Press Enter to close..."
read _dummy || true
