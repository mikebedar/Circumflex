#!/bin/zsh
# Draws the pictures in Docs/Cookbook.md again, with the code that's there. Look at them before you commit them.
#
# It takes cwebp to make them small enough to be in the repository: brew install webp.
set -e
cd "${0:A:h}/.."
export CIRCUMFLEX_PROOFS=$(mktemp -d)
# The tests say that a picture is out of date until it's been put into the document.
Scripts/test.sh CookbookTests || true
mkdir -p Docs/Images/Cookbook
for picture in "$CIRCUMFLEX_PROOFS"/cookbook\ *.png; do
    cwebp -quiet -q 70 -m 6 -sharp_yuv "$picture" -o "Docs/Images/Cookbook/${${picture:t:r}#cookbook }.webp"
done
