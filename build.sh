#!/bin/bash

# Build script for Yggdrasil mini container runtime

echo "Building Yggdrasil mini container runtime..."

# Check if Odin is installed
if ! command -v odin &> /dev/null; then
    echo "Error: Odin compiler not found. Please install Odin first."
    echo "Visit: https://odin-lang.org/docs/install/"
    exit 1
fi

# Build the project
echo "Compiling main.odin with modular structure..."
odin build . -out:ygg

if [ $? -eq 0 ]; then
    echo "Build successful! Binary created: ygg"
    echo ""
    echo "Usage examples:"
    echo "  ./ygg create mycontainer --rootfs ./rootfs -- /bin/sh"
    echo "  ./ygg start mycontainer"
    echo "  ./ygg ps"
    echo "  ./ygg delete mycontainer"
    echo "  ./ygg exec mycontainer /bin/ls"
else
    echo "Build failed!"
    exit 1
fi
