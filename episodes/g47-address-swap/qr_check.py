"""g47 — the DEFENSIVE half of the QR demo:
decode a QR image and compare it with the address you expect.

usage: python qr_check.py <qr_image.png> <expected_address>
Strips an optional 'ethereum:' / 'bitcoin:' prefix and any '@chain' / '?params' before comparing.
"""
import re
import sys

import cv2

img, expected = sys.argv[1], sys.argv[2]
data, _, _ = cv2.QRCodeDetector().detectAndDecode(cv2.imread(img))
if not data:
    sys.exit("no QR code found in the image")
addr = re.sub(r"^[a-z]+:", "", data, flags=re.I).split("@")[0].split("?")[0]
print(f"QR contains : {data}")
print(f"address     : {addr}")
print(f"you expected: {expected}")
same = addr.lower() == expected.lower()
print("MATCH" if same else "MISMATCH - do not send")
sys.exit(0 if same else 1)
