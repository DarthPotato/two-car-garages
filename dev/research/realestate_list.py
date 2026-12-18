"""List every property in realestate_data.zmt.xml: its label hash, property id, and its points (vehicle spots first).

Usage: python -I realestate_list.py <realestate_data.zmt.xml> [<catalog_sp.zmt.xml>]
With the catalog, also prints each property's garage item(s) (garage_01/02/03) through its contents template.
"""
import sys
import xml.etree.ElementTree as ET

def joaat(s):
    h = 0
    for c in s.lower().encode():
        h = (h + c) & 0xffffffff; h = (h + (h << 10)) & 0xffffffff; h ^= h >> 6
    h = (h + (h << 3)) & 0xffffffff; h ^= h >> 11; h = (h + (h << 15)) & 0xffffffff
    return h

NAMES = {joaat('slotid_vehicle_%d' % i): 'vehicle_%d' % i for i in range(8)}
GARAGE = {joaat('garage_01'): 'garage_01', joaat('garage_02'): 'garage_02', joaat('garage_03'): 'garage_03'}
SLOTS = {joaat('slotid_garage_container'): 'indoor', joaat('slotid_garage_container_ambient'): 'parking'}

def h(text):
    return int(text, 16) if text and text.startswith('0x') else None

def garages_by_property(catalog):
    """property id -> [(container slot, garage item)], via the property item's template (field _0x093520C7)."""
    root = ET.parse(catalog).getroot()
    templates, props = {}, {}
    for it in root.iter('Item'):
        body = it.find('_0x063FA3F2')
        if body is None:
            continue
        key = body.findtext('kEY')
        if body.get('type') == '_0x6B6CD5A2':
            out = []
            kids = body.find('_0xC53812FF')
            for c in (kids.findall('Item') if kids is not None else []):
                slot = c.findtext('_0xAC2F285C')
                for g in (c.find('_0xC53812FF').findall('Item') if c.find('_0xC53812FF') is not None else []):
                    gk = int.from_bytes(bytes.fromhex(g.findtext('kEY')), 'little')
                    if gk in GARAGE:
                        out.append((SLOTS.get(int.from_bytes(bytes.fromhex(slot), 'little'), slot), GARAGE[gk]))
            if out:
                templates[int.from_bytes(bytes.fromhex(key[:8]), 'little')] = out
        elif body.get('type') == '_0x78A842AD' and key and len(key) == 8:
            t = body.findtext('_0x093520C7')
            if t and t != '00000000':
                props.setdefault(int.from_bytes(bytes.fromhex(key), 'little'), int.from_bytes(bytes.fromhex(t), 'little'))
    return {p: templates[t] for p, t in props.items() if t in templates}

def main(path, catalog=None):
    gar = garages_by_property(catalog) if catalog else {}
    root = ET.parse(path).getroot()
    for prop in root.find('_0xB411FA7E').findall('Item'):
        label = prop.findtext('_0x6098A50E')
        body = prop.find('_0x063FA3F2')
        pid = body.find('_0x7EB9F83A').findtext('_0x18C30179')
        kind = body.find('_0x7EB9F83A').findtext('_0x838F54A2')
        pts = []
        for p in body.find('_0xC24408FC').findall('Item'):
            raw = p.findtext('_0xACEC22BE') or '?'
            pid_h = h(raw)
            pos = [float(x) for x in p.findtext('_0x0C928991').split(',')[:3]]
            pname = NAMES.get(pid_h, '0x%08x' % pid_h) if pid_h is not None else raw
            pts.append((pname, pos, float(p.findtext('_0xE8ABC762'))))
        g = gar.get(h(pid), [])
        print('%s  property %s  kind %s  garage %s' % (label, pid, kind, ', '.join('%s %s' % x for x in g) or '-'))
        for n, pos, hd in sorted(pts, key=lambda x: (not x[0].startswith('vehicle'), x[0])):
            if pos != [0.0, 0.0, 0.0]:
                print('    %-11s %10.3f %10.3f %8.3f  heading %6.3f' % (n, pos[0], pos[1], pos[2], hd))

main(*sys.argv[1:])
