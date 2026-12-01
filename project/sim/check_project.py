#!/usr/bin/env python3
"""Lightweight cross-file integrity checker, NOT a Verilog compiler."""
from pathlib import Path
import re, sys, xml.etree.ElementTree as ET
root=Path(__file__).resolve().parents[1]
files=list((root/'src').glob('*.v'))
texts={p.stem:p.read_text(encoding='utf-8') for p in files}
modules={}
for p in files:
    t=re.sub(r'//[^\n]*|/\*[\s\S]*?\*/', '', p.read_text(encoding='utf-8'))
    names=re.findall(r'\bmodule\s+(\w+)',t)
    assert len(names)==1,(p,names)
    assert len(re.findall(r'\bendmodule\b',t))==1,p
    modules[names[0]]=p
needed={'robot_gamepad_v3_top','controller_cdc','line_search','mecanum_mix','motor_driver','pad_decode','usb_input_core','gamepad_mode_control'}
assert needed <= modules.keys(), needed-modules.keys()
checks={
 'robot_gamepad_v3_top.v':['controller_cdc u_controller_cdc','gamepad_mode_control #','motor_driver #','line_search u_line', '.m1_cmd(drive_m1_cmd)', '.m4_cmd(drive_m4_cmd)'],
 'usb_input_core.v':['.digital_act(digital_act)', '.axis_x(axis_x)', 'dev_type != 3\'d4'],
 'gamepad_mode_control.v':['controller_update','scale_axis','report_age','manual_drive_enable','mecanum_mix #'],
 'line_search.v':['KP_NUM','KI_NUM','KD_NUM','fault_stop','last_error'],
 'mecanum_mix.v':['m1_cmd = clamp(f - s - r)', 'm2_cmd = clamp(f + s + r)', 'm3_cmd = clamp(f + s - r)', 'm4_cmd = clamp(f - s + r)'],
 'motor_4_banh_doc_lap.v':['RAMP_STEP','current1','target1','!enable','m4_cmd'],
 'pad_decode.v':['hid_x[7:0]','digital_act','axis_valid'],
 'controller_cdc.v':['ack_s2','req_s2','payload','dst_update']
}
for name, words in checks.items():
    content=(root/'src'/name).read_text(encoding='utf-8')
    for word in words:
        assert word in content,(name,word)
assert 'forward(drive_forward)' not in texts['robot_gamepad_v3_top']
assert (root/'src'/'controller_cdc.v').exists()
packaged_artifacts=[p for folder in ('src','sim') for p in (root/folder).rglob('*')
                    if p.is_file() and p.suffix.lower() in {'.bin','.binx','.fs','.bit','.vvp'}]
assert not packaged_artifacts, f'Keep generated build/simulation artifacts outside src and sim: {packaged_artifacts}'
proj=ET.parse(root/'robot_gamepad_v3.gprj')
paths={e.attrib['path'] for e in proj.findall('.//File')}
for v in files:
    assert 'src/'+v.name in paths, f'{v} missing from .gprj'
tcl=(root/'build.tcl').read_text()
for v in files:
    assert 'add_file src/'+v.name in tcl, f'{v} missing from build.tcl'
for constraint in ['src/robot_gamepad_v3.cst','src/robot_gamepad_v3.sdc']:
    assert constraint in paths and 'add_file '+constraint in tcl
print(f'PASS static integrity: {len(files)} modules, project references and safe packaging')
print('NOTE: this checker does not compile RTL or verify timing/behavior; run the simulator and Gowin EDA separately.')
