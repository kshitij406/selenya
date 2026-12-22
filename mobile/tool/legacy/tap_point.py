"""Prints the middle of the element with this text in a uiautomator dump.

An element with exactly this text comes before one that only contains it.
"""
import re
import sys

found = []
for node in re.findall(r"<node [^>]*>", sys.stdin.buffer.read().decode("utf8", "replace")):
    texts = re.findall(r'(?:text|content-desc)="([^"]*)"', node)
    box = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', node)
    if box and any(sys.argv[1] in text for text in texts):
        left, top, right, bottom = map(int, box.groups())
        if right > left and bottom > top:
            found.append((sys.argv[1] not in texts, (left + right) // 2, (top + bottom) // 2))
if not found:
    sys.exit(1)
print(*min(found, key=lambda item: item[0])[1:])
