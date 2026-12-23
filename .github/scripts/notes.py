# Prints the release page text for one version, from CHANGELOG.md.
import re, sys
v = sys.argv[1]
s = open('CHANGELOG.md').read()
s = re.search(r'^## ' + re.escape(v) + r'\n(.*?)(?=^## |\Z)', s, re.S | re.M).group(1)
s = re.sub(r'\*\*Release name:\*\*.*\n', '', s).strip()
s = re.sub(r'^- ([^.\n]{3,40}\.) (?=\S)', r'- **\1** ', s, flags=re.M)
if v == 'v1.0.8' or v >= 'v1.1.2':
    s = '![The Same Page window](https://raw.githubusercontent.com/Averwing/Same-Page/main/art/preview.png)\n\n' + s
print(s + '''

---

**To install:** close the game, download **SamePage.zip** below, and put the `SamePage` folder from inside it in `World of Warcraft/_forever_/Interface/AddOns/`. For WoW: Forever 1.60.1.''')
