class_name SFPlaces
extends RefCounted
## Viewing spots: where to stand and what to look at, as latitude / longitude.
## "raise" lifts the spot above the ground (bridge decks).

const LIST := [
	{"name": "Alamo Square - Painted Ladies", "at": [37.77622, -122.43340], "look": [37.77626, -122.43262], "snap": false},
	{"name": "Twin Peaks", "at": [37.75332, -122.44743], "look": [37.79200, -122.39900], "snap": false},
	{"name": "Market Street", "at": [37.78930, -122.40140], "look": [37.79500, -122.39420]},
	{"name": "Transamerica Pyramid", "at": [37.79650, -122.40450], "look": [37.79520, -122.40280]},
	{"name": "Salesforce Tower", "at": [37.78720, -122.39980], "look": [37.78970, -122.39690]},
	{"name": "Ferry Building", "at": [37.79430, -122.39550], "look": [37.79550, -122.39370]},
	{"name": "Chinatown - Grant Avenue", "at": [37.79080, -122.40570], "look": [37.79500, -122.40660]},
	{"name": "Coit Tower", "at": [37.80120, -122.40640], "look": [37.80240, -122.40580], "snap": false},
	{"name": "Lombard Street", "at": [37.80199, -122.41792], "look": [37.80214, -122.41910]},
	{"name": "Fisherman's Wharf", "at": [37.80800, -122.41560], "look": [37.80900, -122.41700]},
	{"name": "Palace of Fine Arts", "at": [37.80270, -122.44680], "look": [37.80290, -122.44840], "snap": false},
	{"name": "Golden Gate - Crissy Field", "at": [37.80620, -122.46700], "look": [37.81900, -122.47850], "snap": false},
	{"name": "On the Golden Gate Bridge", "at": [37.81080, -122.47735], "look": [37.82550, -122.47915], "bridge": true},
	{"name": "City Hall", "at": [37.77945, -122.41790], "look": [37.77928, -122.41930], "snap": false},
	{"name": "Haight and Ashbury", "at": [37.77000, -122.44640], "look": [37.76980, -122.44900]},
	{"name": "Mission Dolores Park", "at": [37.75900, -122.42600], "look": [37.77500, -122.41800], "snap": false},
	{"name": "Sutro Tower", "at": [37.75800, -122.45250], "look": [37.75520, -122.45280]},
	{"name": "Sunset District", "at": [37.75360, -122.49400], "look": [37.75360, -122.50500]},
	{"name": "Ocean Beach", "at": [37.75960, -122.51000], "look": [37.77700, -122.51300], "snap": false},
	{"name": "Alcatraz", "at": [37.82600, -122.42220], "look": [37.82700, -122.42330], "snap": false},
	{"name": "Japanese Tea Garden - koi pond", "at": [37.76994, -122.47012], "look": [37.76993, -122.46990], "snap": false},
]
