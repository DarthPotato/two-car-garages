"""List the item catalog's contents templates (type _0x6B6CD5A2) that hold a garage_0N item.

Usage: python -I garage_templates.py <catalog_sp.zmt.xml>
Prints each template's key, the item and slot above the garage item, the garage item, and every other place in the
file that mentions the template's key (so we can see which property points at it).
"""
import sys
import xml.etree.ElementTree as ET

def joaat(s):
    h = 0
    for c in s.lower().encode():
        h = (h + c) & 0xffffffff; h = (h + (h << 10)) & 0xffffffff; h ^= h >> 6
    h = (h + (h << 3)) & 0xffffffff; h ^= h >> 11; h = (h + (h << 15)) & 0xffffffff
    return h

def le(h):  # how the XML writes a 32-bit hash
    return h.to_bytes(4, 'little').hex()

def val(hexle):  # back to the hash value
    return int.from_bytes(bytes.fromhex(hexle[:8]), 'little')

NAMES = {}
for n in ['garage_01', 'garage_02', 'garage_03', 'slotid_garage', 'slotid_garage_container',
          'slotid_garage_container_ambient', 'slotid_property', 'property_storage', 'garage_container']:
    NAMES[joaat(n)] = n
for i in range(8):
    NAMES[joaat('slotid_vehicle_%d' % i)] = 'slotid_vehicle_%d' % i
GARAGES = {joaat('garage_01'): 1, joaat('garage_02'): 2, joaat('garage_03'): 3}

def name(h):
    return NAMES.get(h, '0x%08x' % h)

def walk(item, path, out):
    key = item.findtext('kEY')
    slot = item.findtext('_0xAC2F285C')
    if key and slot and len(key) == 8:
        k = val(key)
        here = path + [(k, val(slot), item.findtext('_0x9EA8B8F4'))]
        if k in GARAGES:
            out.append(here)
        kids = item.find('_0xC53812FF')
        if kids is not None:
            for c in kids.findall('Item'):
                walk(c, here, out)

def main(path):
    root = ET.parse(path).getroot()
    found = []
    for tmpl in root.iter('Item'):
        body = tmpl.find('_0x063FA3F2')
        if body is None or body.get('type') != '_0x6B6CD5A2':
            continue
        key = body.findtext('kEY')
        kids = body.find('_0xC53812FF')
        if kids is None:
            continue
        hits = []
        for c in kids.findall('Item'):
            walk(c, [], hits)
        if hits:
            found.append((key, hits))
    text = open(path, encoding='utf-8').read()
    for key, hits in found:
        refs = text.count(key) - 2  # its own two mentions (_0x6098A50E and kEY)
        print('template %s (0x%x)  mentioned %d more times' % (key, int.from_bytes(bytes.fromhex(key), 'little'), refs))
        for h in hits:
            print('   ' + '  >  '.join('%s in %s x%s' % (name(k), name(s), n) for k, s, n in h))
    print('%d templates hold a garage item' % len(found))

main(sys.argv[1])
