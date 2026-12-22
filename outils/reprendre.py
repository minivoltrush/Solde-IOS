#!/usr/bin/env python3
"""Reprend le code de l'app depuis une copie de Solde-app : python3 outils/reprendre.py ../solde-app
   solde/ est une copie exacte (src/, build.py, tests Node) ; on n'y change jamais rien à la main.
   Ensuite : python3 outils/adapter.py (l'interface de l'iPhone), puis les tests."""
import os, re, shutil, subprocess, sys
ICI = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if len(sys.argv) < 2: sys.exit(__doc__)
SRC, DST = os.path.abspath(sys.argv[1]), os.path.join(ICI, 'solde')
sale = subprocess.run(['git', '-C', SRC, 'status', '--porcelain', 'src', 'build.py', 'test'], capture_output=True, text=True).stdout.strip()
if sale: sys.exit('Solde-app a des changements non enregistrés : on ne reprend que des versions publiées.\n' + sale)
shutil.rmtree(DST, ignore_errors=True); os.makedirs(os.path.join(DST, 'test', 'golden'))
shutil.copytree(os.path.join(SRC, 'src'), os.path.join(DST, 'src')); shutil.copy(os.path.join(SRC, 'build.py'), DST)
for f in sorted(os.listdir(os.path.join(SRC, 'test'))):
    if f.endswith('.js') and f not in ('enable-banking.js', 'miroir.js') or f == 'fixture.json': shutil.copy(os.path.join(SRC, 'test', f), os.path.join(DST, 'test'))
shutil.copy(os.path.join(SRC, 'test', 'golden', 'etat.json'), os.path.join(DST, 'test', 'golden', 'etat.json'))
v = re.search(r"const LOG = \[\n\s*\['([\d.]+)'", open(os.path.join(DST, 'src/ui/reglages/journal-des-versions.js'), encoding='utf-8').read()).group(1)
c = subprocess.run(['git', '-C', SRC, 'rev-parse', 'HEAD'], capture_output=True, text=True).stdout.strip()
open(os.path.join(DST, 'VERSION'), 'w').write(v + '\n' + c + '\n')
print('Solde-app', v, c[:7])
