# GS Transporter Tools - resources: gsres.py res/gst.py OUT en|it
import os, runpy
_here = os.path.dirname(__file__)
_strings = lambda l: runpy.run_path(os.path.join(_here, 'strings_%s.py' % l))['S']
S = _strings(args[0])
_bad = runpy.run_path(os.path.join(_here, 'check.py'))['check'](S, _strings('en'))
if _bad:
	raise Error('strings_%s.py:\n  ' % args[0] + '\n  '.join(_bad))

tool_startup(0x4080,         # 640 mode, QuickDraw II fast port aware
	(3, 0x0100),    # Misc Tools
	(4, 0x0100),    # QuickDraw II
	(5, 0x0100),    # Desk Manager
	(6, 0x0100),    # Event Manager
	(10, 0x0100),   # SANE
	(11, 0x0100),   # Integer Math
	(14, 0x0100),   # Window Manager
	(15, 0x0100),   # Menu Manager
	(16, 0x0100),   # Control Manager
	(18, 0x0100),   # QuickDraw II Auxiliary
	(20, 0x0100),   # LineEdit
	(21, 0x0100),   # Dialog Manager
	(23, 0x0100))   # Standard File

menu_bar(
	menu(1, S['m_apple'],
		item(S['i_about'], id = 0x0100, divider = True)),
	menu(2, S['m_file'],
		item(S['i_newln'], "Nn", id = 0x0101),
		item(S['i_newdk'], id = 0x0102),
		item(S['i_enlarge'], id = 0x0107, divider = True),
		item(S['i_close'], "Ww", id = 255, divider = True),
		item(S['i_quit'], "Qq", id = 0x0103)),
	menu(3, S['m_edit'],
		item(S['i_undo'], "Zz", id = 250, divider = True),
		item(S['i_cut'], "Xx", id = 251),
		item(S['i_copy'], "Cc", id = 252),
		item(S['i_paste'], "Vv", id = 253),
		item(S['i_clear'], id = 254)),
	menu(4, S['m_card'],
		item(S['i_diag'], "Ii", id = 0x0104),
		item(S['i_ram'], id = 0x0105, divider = True),
		item(S['i_setup'], id = 0x0106)),
	menu(5, S['m_transfer'],
		item(S['i_conv'], "Kk", id = 0x010A, divider = True),
		item(S['i_share'], "Ff", id = 0x0108),
		item(S['i_hdimg'], "Dd", id = 0x0109)))

alert(1, S['a_about'])
alert(2, S['a_notyet'])
alert(3, S['a_newsize'])
alert(4, S['a_ensize'])
alert(5, S['a_done'])
alert(6, S['a_err'])
alert(7, S['a_toolong'])
alert(8, S['a_notpc'])
alert(9, S['a_small'])
alert(10, S['a_cfgok'])
alert(11, S['a_nocfg'])
alert(12, S['a_full'])
alert(13, S['a_noroom'])
string(0x1001, S['p_new'])
string(0x1002, S['p_old'])
string(0x1003, S['p_big'])
version(S['version'], S['short'], S['long'])
comment(1, S['long'] + " - MIT License")
string(0x1004, S['p_pick'])
alert(14, S['a_cfgerr'])
string(0x1006, S['p_share'])

# ---- Settings: a window like a Control Panel ----
edit_default(0x1005)
LX, EX, EX2 = 132, 252, 556            # labels, controls, the ... buttons
window(1, (24, 12, 198, 628), S['w_set'],
	label(62, 0, 124, S['s_name'], 1),
	label(76, 0, 124, S['s_what'], 1, 20),
	label(8, LX, EX - 4, S['l_c']),  edit(10, 6, EX, EX2 - 6, 0xF002),
	button(20, 6, EX2, 604, S['b_pick']),
	label(24, LX, EX - 4, S['l_d']), edit(11, 22, EX, EX2 - 6),
	button(21, 22, EX2, 604, S['b_pick']),
	label(40, LX, EX - 4, S['l_a']), edit(12, 38, EX, EX2 - 6),
	button(22, 38, EX2, 604, S['b_pick']),
	label(56, LX, EX - 4, S['l_b']), edit(13, 54, EX, EX2 - 6),
	button(23, 54, EX2, 604, S['b_pick']),
	popup(30, 72, LX, 380, EX - LX, S['l_ems'],
		[S['e_off'], S['e_auto']] + S['e_kb'], 0x301),
	popup(31, 72, 392, 604, 118, S['l_net'],
		[S['e_off']] + [S['n_slot'] + str(n) for n in range(1, 8)], 0x311),
	check(40, 91, LX, 306, S['c_spk']),
	check(39, 91, 310, 392, "AdLib"),
	popup(32, 89, 386, 604, 86, S['l_vid'], S['v_items'], 0x321),
	label(108, LX, EX - 4, S['l_comp']),
	radio(41, 107, EX, EX + 50, S['r_off'], 1),
	radio(42, 107, EX + 58, EX + 112, S['r_auto'], 1),
	radio(43, 107, EX + 120, EX + 166, S['r_on'], 1),
	label(124, LX, EX - 4, S['l_prn']),
	radio(44, 123, EX, EX + 50, S['r_off'], 2),
	radio(45, 123, EX + 58, EX + 180, S['r_pport'], 2),
	radio(46, 123, EX + 188, EX + 236, S['r_file'], 2),
	edit(14, 122, EX + 250, 604),
	label(140, LX, EX - 4, S['l_com']),
	radio(47, 139, EX, EX + 50, S['r_off'], 3),
	radio(48, 139, EX + 58, EX + 180, S['r_mport'], 3),
	radio(49, 139, EX + 188, EX + 318, S['r_pport'], 3),
	label(118, 0, 124, S['s_note'], 1, 40),
	button(2, 156, 434, 512, S['b_cancel'], key = 0x1B),
	button(1, 156, 524, 604, S['b_save'], flag = 1, key = 0x0D),
	frame = 0x80A0)

# ---- Exchange > Shared Folder...: the same code and frame as Settings ----
window(3, (40, 12, 154, 628), S['w_share'],
	label(62, 0, 124, S['s_name'], 1),
	label(76, 0, 124, S['s_share'], 1, 20),
	check(34, 8, LX, 604, S['c_share']),
	label(28, LX, 212, S['l_folder']), edit(15, 26, 212, EX2 - 6, 0xF002),
	button(24, 26, EX2, 604, S['b_pick']),
	popup(33, 44, LX, 300, 80, S['l_drive'], [c + ":" for c in "EFGHIJ"], 0x331),
	label(62, LX, 604, S['s_shnote'], 0, 30),
	button(2, 94, 434, 512, S['b_cancel'], key = 0x1B),
	button(1, 94, 524, 604, S['b_save'], flag = 1, key = 0x0D),
	frame = 0x80A0)

# ---- Exchange > 1.2 and 1.44 MB Images...: Settings' boxes 12 and 13 ----
window(4, (40, 12, 164, 628), S['w_hdimg'],
	label(62, 0, 124, S['s_name'], 1),
	label(76, 0, 124, S['s_hdimg'], 1, 20),
	label(8, LX, 604, S['s_hdonly'], 0, 30),
	label(46, LX, 212, S['l_a']), edit(12, 44, 212, EX2 - 6, 0xF002),
	button(22, 44, EX2, 604, S['b_pick']),
	label(64, LX, 212, S['l_b']), edit(13, 62, 212, EX2 - 6),
	button(23, 62, EX2, 604, S['b_pick']),
	label(82, LX, 604, S['s_hdnote'], 0, 20),
	button(2, 104, 434, 512, S['b_cancel'], key = 0x1B),
	button(1, 104, 524, 604, S['b_save'], flag = 1, key = 0x0D),
	frame = 0x80A0)
alert(17, S['a_nothd'])
alert(18, S['a_nofile'])

# ---- Exchange > Convert Files...: src/convert.s ----
_cp = label(100, LX, 604, S['s_cvcp'], 0, 20, number = 38)     # with 850 and 437 only
_nt = label(78, LX, 604, S['s_cvnote'], 0, 20, number = 46)
_nb = label(78, LX, 604, S['s_cvntab'], 0, 30, number = 47)
window(5, (34, 12, 184, 628), S['w_conv'],
	label(62, 0, 124, S['s_name'], 1),
	label(76, 0, 124, S['s_conv'], 1, 20),
	label(8, LX, 208, S['l_cvfile']),
	popup(35, 24, LX, 604, 80, S['l_cvfrom'], S['v_cvfrom'], 0x341),
	popup(36, 42, LX, 604, 80, S['l_cvto'], S['v_cvto'], 0x351),
	check(37, 61, LX, 604, S['c_cvjoin']),
	_nt, _cp, _nb,
	popup(44, 42, LX, 604, 80, S['l_cvto'], S['v_cvtab'], 0x361),
	check(45, 61, LX, 604, S['c_cvhdr']),
	button(2, 128, 400, 478, S['b_cancel'], key = 0x1B),
	button(1, 128, 490, 604, S['b_cvgo'], flag = 1, key = 0x0D),
	frame = 0x80A0)
string(0x1007, S['p_cvin'])
string(0x1008, S['p_cvout'])
for i, k in enumerate(['a_cverr', 'a_cvbin', 'a_cvbad', 'a_cvsame', 'a_cvdone', 'a_cvloss', 'a_cvnot', 'a_cvtab', 'a_cvmany']):
	alert(19 + i, S[k])

# ---- Diagnostics: the same frame; the values are drawn by src/diag.s ----
for i, t in enumerate([S['d_slot'], S['d_nf'], S['d_unset'], S['d_free'], S['d_found'], S['d_none']]):
	string(0x1101 + i, t)
for i, t in enumerate(S['d_ports'] + [S['d_card'], S['d_disk'], S['d_sport']]):
	string(0x1111 + i, t)
DY = 14                                 # rows: 6, 20, ...
window(2, (24, 12, 198, 628), S['w_diag'],
	label(62, 0, 124, S['s_name'], 1),
	label(76, 0, 124, S['s_what2'], 1, 20),
	*[label(6 + DY * i, LX, 246, S[k]) for i, k in enumerate(
		['l_pct', 'l_net', 'l_bios', 'l_c', 'l_d', 'l_a', 'l_b', 'l_mem', 'l_sys'])],
	label(6, 440, 604, S['l_slots']),
	button(1, 156, 524, 604, S['b_ok'], flag = 1, key = 0x0D),
	frame = 0x80A0)

# ---- RAM test (src/ramtest.s): its alerts and the texts of its screen ----
alert(15, S['a_ramask'])
alert(16, S['a_nocard'])
for i, k in enumerate(['t_title', 't_pass', 't_write', 't_check', 't_addr', 't_found',
		't_bad', 't_good', 't_errs', 't_testing', 't_esc', 't_end', 't_nomap']):
	string(0x1120 + i, S[k])

# ---- texts that the program puts together, or writes in files ----
for i, k in enumerate(['f_new', 'f_big', 'f_folder', 'x_boot', 'x_field']):
	string(0x1009 + i, S[k])
for i, k in enumerate(['u_kb', 'u_mb', 'u_sep']):
	string(0x1131 + i, S[k])
for i, t in enumerate(S['v_cvkinds']):
	string(0x1141 + i, t)
