class_name AssetSets

# Made by tools/install_pieces.py from the art source's places.json: do not edit.
# Ready-made assets of several parts. "parts": [piece, metres east, metres
# north, turn in degrees counterclockwise] about the asset's middle;
# "glows": sheets of light, four corners each as [east, north, up];
# "lights": [east, north, up].

const SETS := {
	"split_tor_a": {"parts": [["split_tor_a", 0, 0, 0]],
		"glows": [], "lights": []},
	"split_tor_b": {"parts": [["split_tor_b", 0, 0, 0]],
		"glows": [], "lights": []},
	"split_tor_c": {"parts": [["split_tor_c", 0, 0, 0]],
		"glows": [], "lights": []},
	"split_tor_d": {"parts": [["split_tor_d", 0, 0, 0]],
		"glows": [], "lights": []},
	"lancet_a": {"parts": [["lancet_a", 0, 0, 0]],
		"glows": [], "lights": []},
	"lancet_b": {"parts": [["lancet_b", 0, 0, 0]],
		"glows": [], "lights": []},
	"lancet_c": {"parts": [["lancet_c", 0, 0, 0]],
		"glows": [], "lights": []},
	"drift_block_a": {"parts": [["drift_block_a", 0, 0, 0]],
		"glows": [], "lights": []},
	"drift_block_b": {"parts": [["drift_block_b", 0, 0, 0]],
		"glows": [], "lights": []},
	"drift_block_c": {"parts": [["drift_block_c", 0, 0, 0]],
		"glows": [], "lights": []},
	"drift_block_d": {"parts": [["drift_block_d", 0, 0, 0]],
		"glows": [], "lights": []},
	"keel_a": {"parts": [["keel_a", 0, 0, 0]],
		"glows": [], "lights": []},
	"keel_b": {"parts": [["keel_b", 0, 0, 0]],
		"glows": [], "lights": []},
	"wraith_gate": {"parts": [["wraith_gate", 0, 0, 0], ["gate_shard_a", -25, 9, 22], ["gate_shard_b", 26, 4, -19]],
		"glows": [[[-8.87, 0, 0], [8.87, 0, 0], [8.95, 0, 26.52], [-8.95, 0, 26.52]]], "lights": []},
	"ossuary": {"parts": [["ossuary_spine", 0, 0, 0], ["rib_a", -20.5, 12, 48], ["rib_b", -18, 0, 73], ["rib_c", -14, -14, 118], ["rib_a", 20.5, 12, -48], ["rib_b", 18, 0, -73], ["rib_c", 14, -14, -118]],
		"glows": [], "lights": []},
	"sunken_barrow": {"parts": [["barrow_mouth", 0, 0, 0]],
		"glows": [[[-3.24, -2, 0], [3.24, -2, 0], [3.24, -2, 12.53], [-3.24, -2, 12.53]]], "lights": [[0, 1, 3]]},
	"broken_crypt": {"parts": [["crypt_gate", 0, -12, 0], ["crypt_guard", 0, 9.64, 0], ["sarcophagus", -2, -2, -15], ["fallen_column", 4, 2, 33], ["crypt_wall_a", -6.129, -11.94, 180], ["crypt_wall_a", -9.38, -8.59, 90], ["crypt_wall_b", -9.38, 0.11, 90], ["crypt_wall_c", -9.38, 5.84, 90], ["apse_pair", -3.81, 12.4, 16], ["apse_pair", -8.39, 9.252, 65], ["crypt_wall_a", 6.129, -11.94, 180], ["crypt_wall_a", 9.38, -8.59, -90], ["crypt_wall_b", 9.38, 0.11, -90], ["crypt_wall_c", 9.38, 5.84, -90], ["apse_pair", 3.81, 12.4, -16], ["apse_pair", 8.39, 9.252, -65]],
		"glows": [], "lights": []},
	"overlook": {"parts": [["sun_marker", 0, -6, 0], ["waystone_a", 4.39, -4.09, 47], ["waystone_b", 5.89, -1.14, 79], ["waystone_c", 5.6, 2.15, 111], ["waystone_d", -4.39, -4.09, -47], ["waystone_e", -5.89, -1.14, -79], ["waystone_f", -5.6, 2.15, -111]],
		"glows": [], "lights": []},
	"beach_wreck": {"parts": [["eye_bow", 5.07951, -0.14199, 0], ["split_stern", -5.51552, -0.13968, 0], ["lost_spar", -0.6787, 2.89085, 12.7], ["port_rail", -0.76145, -1.88271, 1], ["whale_0", 1.486, 0.56418, -8], ["whale_1", 0.60433, 0.43538, -6], ["whale_2", -0.22231, 0.30608, -4], ["whale_3", -1.10706, 0.17761, -2], ["whale_4", -1.93378, 0.04983, 0], ["whale_5", -2.87831, -0.08374, 2], ["whale_6", -3.75691, -0.21588, 4], ["whale_7", -4.54368, -0.33621, 6]],
		"glows": [], "lights": []},
}
