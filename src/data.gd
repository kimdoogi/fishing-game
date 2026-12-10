extends RefCounted
## Shared game data: species, sea zones, landmarks and land. Fishing, the world
## builder, the atmosphere, the chart and the encyclopedia all read from here.
##
## World layout (north = open sea = -Z):
##   갈매기항 at the origin, 등대섬 just off it, 앞바다 around both.
##   산호 여울 to the north-west, 안개 군도 to the north-east, 폭풍 해협 due north,
##   유빙 해역 and 심연 해구 beyond the storm, and 지도 밖 at the far north.

const ISLAND := Vector2(260.0, -420.0)    # lighthouse island centre, world x/z
const ISLAND_LAND_R := 105.0
const ISLAND_ZONE_R := 240.0
const COAST_R := 620.0
const LAND_TOP := 1.6

## Ring zones: centre and radius in world x/z. Order matters for the chart legend.
const ZONE_ORDER: Array = ["harbor", "coast", "island", "coral", "fog", "storm", "ice", "trench", "beyond", "deep"]
const ZONES: Dictionary = {
	"harbor": {"name": "갈매기항 안", "icon": "harbor", "desc": "우리 항구. 수산시장과 낚시점이 있다.", "color": Color(0.47, 0.88, 0.85), "label_at": Vector2(0.0, -24.0)},
	"coast": {"name": "앞바다", "icon": "fish_school", "desc": "잔잔한 앞바다. 처음 낚시하기 좋다.", "color": Color(0.25, 0.70, 0.80), "label_at": Vector2(-330.0, -110.0)},
	"island": {"name": "등대섬 주변", "icon": "lighthouse", "desc": "빨간 등대가 서 있는 섬. 참돔이 몰린다.", "color": Color(0.36, 0.80, 0.80), "label_at": Vector2(300.0, -180.0),
		"center": Vector2(260.0, -420.0), "radius": 240.0},
	"coral": {"name": "산호 여울", "icon": "coral", "desc": "물이 맑고 얕다. 난파선 근처가 명당.", "color": Color(0.42, 0.93, 0.80), "label_at": Vector2(-750.0, -650.0),
		"center": Vector2(-750.0, -650.0), "radius": 420.0},
	"fog": {"name": "안개 군도", "icon": "ghost_ship", "desc": "한 치 앞이 안 보인다. 유령선을 봤다는 소문.", "color": Color(0.66, 0.71, 0.77), "label_at": Vector2(900.0, -900.0),
		"center": Vector2(900.0, -900.0), "radius": 460.0},
	"storm": {"name": "폭풍 해협", "icon": "storm", "desc": "집채만 한 파도와 번개. 대물이 산다.", "color": Color(0.22, 0.29, 0.43), "label_at": Vector2(0.0, -1700.0),
		"center": Vector2(0.0, -1700.0), "radius": 520.0},
	"ice": {"name": "유빙 해역", "icon": "iceberg", "desc": "오로라 아래 얼음 바다. 빙산에 부딪치지 말 것.", "color": Color(0.82, 0.93, 0.98), "label_at": Vector2(-1000.0, -2500.0),
		"center": Vector2(-1000.0, -2500.0), "radius": 560.0},
	"trench": {"name": "심연 해구", "icon": "tentacle", "desc": "바닥이 안 보이는 검은 바다. 뭔가 빛난다.", "color": Color(0.16, 0.09, 0.30), "label_at": Vector2(1000.0, -2500.0),
		"center": Vector2(1000.0, -2500.0), "radius": 560.0},
	"beyond": {"name": "지도 밖", "icon": "sky_whale", "desc": "물이 하늘로 흐르고 고래가 난다.", "color": Color(0.82, 0.72, 1.0), "label_at": Vector2(0.0, -3500.0),
		"center": Vector2(0.0, -3500.0), "radius": 600.0},
	"deep": {"name": "먼바다", "icon": "anchor", "desc": "구역 사이의 넓은 바다. 참다랑어가 지나간다.", "color": Color(0.11, 0.38, 0.60), "label_at": Vector2(-600.0, -1300.0)},
}
const RING_ZONES: Array = ["island", "coral", "fog", "storm", "ice", "trench", "beyond"]

## How each zone looks. Anything missing falls back to "coast".
##   sky_top, sky_horizon, fog_color, fog_density, sun_color, sun_energy, ambient,
##   water: shallow, deep, abyss, crest, horizon; clarity; waves; stars; aurora; rain
const LOOKS: Dictionary = {
	"coast": {
		"sky_top": Color(0.22, 0.52, 0.90), "sky_horizon": Color(0.72, 0.90, 0.97),
		"fog_color": Color(0.72, 0.90, 0.97), "fog_density": 0.0011,
		"sun_color": Color(1.0, 0.97, 0.90), "sun_energy": 1.35, "ambient": 1.0,
		"shallow": Color(0.34, 0.95, 0.82), "deep": Color(0.04, 0.60, 0.66), "abyss": Color(0.02, 0.36, 0.52),
		"crest": Color(0.45, 0.95, 0.88), "horizon": Color(0.50, 0.88, 0.90), "clarity": 0.28,
		"waves": 1.0, "stars": 0.0, "aurora": 0.0, "rain": 0.0, "cloud": Color(1.3, 1.3, 1.3),
	},
	"coral": {
		"sky_top": Color(0.16, 0.55, 0.97), "sky_horizon": Color(0.76, 0.95, 1.0),
		"fog_color": Color(0.76, 0.95, 1.0), "fog_density": 0.0008, "sun_energy": 1.5,
		"shallow": Color(0.42, 1.0, 0.86), "deep": Color(0.10, 0.80, 0.82), "abyss": Color(0.04, 0.55, 0.66),
		"crest": Color(0.60, 1.0, 0.92), "horizon": Color(0.55, 0.95, 0.95), "clarity": 0.2, "waves": 0.5,
	},
	"fog": {
		"sky_top": Color(0.56, 0.61, 0.69), "sky_horizon": Color(0.76, 0.79, 0.85),
		"fog_color": Color(0.74, 0.77, 0.83), "fog_density": 0.017,
		"sun_color": Color(0.92, 0.93, 0.98), "sun_energy": 0.55, "ambient": 0.95,
		"shallow": Color(0.55, 0.68, 0.72), "deep": Color(0.22, 0.33, 0.40), "abyss": Color(0.12, 0.18, 0.24),
		"crest": Color(0.62, 0.72, 0.76), "horizon": Color(0.72, 0.77, 0.84), "waves": 0.7,
		"cloud": Color(0.9, 0.92, 0.95),
	},
	"storm": {
		"sky_top": Color(0.10, 0.13, 0.20), "sky_horizon": Color(0.28, 0.33, 0.42),
		"fog_color": Color(0.24, 0.28, 0.35), "fog_density": 0.0055,
		"sun_color": Color(0.70, 0.76, 0.92), "sun_energy": 0.35, "ambient": 0.6,
		"shallow": Color(0.20, 0.33, 0.46), "deep": Color(0.07, 0.13, 0.24), "abyss": Color(0.04, 0.07, 0.15),
		"crest": Color(0.36, 0.50, 0.62), "horizon": Color(0.30, 0.38, 0.50), "waves": 2.3, "rain": 1.0,
		"cloud": Color(0.38, 0.40, 0.46),
	},
	"ice": {
		"sky_top": Color(0.02, 0.04, 0.13), "sky_horizon": Color(0.10, 0.24, 0.38),
		"fog_color": Color(0.10, 0.19, 0.30), "fog_density": 0.0018,
		"sun_color": Color(0.62, 0.76, 1.0), "sun_energy": 0.5, "ambient": 0.6,
		"shallow": Color(0.50, 0.82, 0.95), "deep": Color(0.08, 0.30, 0.50), "abyss": Color(0.04, 0.15, 0.30),
		"crest": Color(0.75, 0.92, 1.0), "horizon": Color(0.40, 0.62, 0.80), "waves": 0.35,
		"stars": 1.0, "aurora": 1.0, "cloud": Color(0.35, 0.42, 0.55),
	},
	"trench": {
		"sky_top": Color(0.07, 0.03, 0.18), "sky_horizon": Color(0.32, 0.17, 0.42),
		"fog_color": Color(0.20, 0.11, 0.30), "fog_density": 0.0028,
		"sun_color": Color(0.92, 0.62, 0.92), "sun_energy": 0.45, "ambient": 0.5,
		"shallow": Color(0.12, 0.12, 0.32), "deep": Color(0.02, 0.02, 0.09), "abyss": Color(0.01, 0.01, 0.04),
		"crest": Color(0.24, 0.20, 0.45), "horizon": Color(0.20, 0.13, 0.36), "clarity": 0.1, "waves": 0.8,
		"stars": 0.6, "cloud": Color(0.45, 0.32, 0.55),
	},
	"beyond": {
		"sky_top": Color(0.60, 0.52, 0.98), "sky_horizon": Color(1.0, 0.80, 0.93),
		"fog_color": Color(1.0, 0.86, 0.95), "fog_density": 0.0014,
		"sun_color": Color(1.0, 0.90, 0.96), "sun_energy": 1.2, "ambient": 1.25,
		"shallow": Color(0.88, 0.80, 1.0), "deep": Color(0.62, 0.55, 0.96), "abyss": Color(0.48, 0.42, 0.86),
		"crest": Color(1.0, 0.88, 0.97), "horizon": Color(1.0, 0.84, 0.96), "waves": 0.5,
		"stars": 0.55, "cloud": Color(1.4, 1.2, 1.35),
	},
}

## strength 0..1 is how hard it fights; zones give its spawn weight in each zone.
## proxy: model to borrow until this species' own model exists.
## Roster and numbers: docs/design/game-design.md section 6.
const FISH: Array = [
	{"id": "fish_horse_mackerel", "name": "전갱이", "min": 18.0, "max": 38.0, "price": 40, "strength": 0.25, "proxy": "",
		"zones": {"harbor": 30.0, "coast": 30.0, "island": 10.0, "coral": 10.0, "fog": 12.0, "ice": 16.0, "trench": 18.0, "beyond": 18.0},
		"desc": "고등어로 오해받는 데 지쳤다."},
	{"id": "fish_mackerel", "name": "고등어", "min": 25.0, "max": 48.0, "price": 60, "strength": 0.35, "proxy": "",
		"zones": {"harbor": 10.0, "coast": 32.0, "island": 14.0, "deep": 12.0, "fog": 8.0, "storm": 6.0, "ice": 12.0, "trench": 12.0, "beyond": 12.0},
		"desc": "등의 물결무늬는 자기도 왜 있는지 모른다."},
	{"id": "fish_rockfish", "name": "우럭", "min": 22.0, "max": 55.0, "price": 110, "strength": 0.45, "proxy": "",
		"zones": {"harbor": 26.0, "coast": 10.0, "island": 16.0, "fog": 14.0},
		"desc": "방파제 바위틈 터줏대감. 매운탕 소리만 들어도 숨는다."},
	{"id": "fish_goby", "name": "망둥어", "min": 8.0, "max": 20.0, "price": 25, "strength": 0.15, "proxy": "fish_rockfish",
		"zones": {"harbor": 30.0},
		"desc": "부두 낚시의 시작. 아무거나 문다. 정말 아무거나."},
	{"id": "fish_greenling", "name": "노래미", "min": 18.0, "max": 40.0, "price": 70, "strength": 0.3, "proxy": "fish_rockfish",
		"zones": {"harbor": 18.0, "coast": 8.0},
		"desc": "바위 사이에서 꾸벅꾸벅 졸다가 잡힌다."},
	{"id": "fish_mullet", "name": "숭어", "min": 30.0, "max": 70.0, "price": 90, "strength": 0.45, "proxy": "fish_mackerel",
		"zones": {"harbor": 14.0, "coast": 10.0},
		"desc": "괜히 수면 위로 펄쩍 뛰어오른다. 이유는 없다."},
	{"id": "fish_black_rockfish", "name": "볼락", "min": 15.0, "max": 30.0, "price": 120, "strength": 0.3, "proxy": "fish_rockfish",
		"zones": {"harbor": 12.0, "island": 10.0},
		"desc": "눈이 커서 밤에도 잘 본다. 본인은 그렇게 생각한다."},
	{"id": "fish_puffer", "name": "복어", "min": 15.0, "max": 35.0, "price": 150, "strength": 0.25, "proxy": "fish_red_seabream",
		"zones": {"harbor": 8.0, "coast": 6.0},
		"desc": "화나면 부푼다. 거의 항상 화나 있다."},
	{"id": "fish_halfbeak", "name": "학꽁치", "min": 20.0, "max": 40.0, "price": 80, "strength": 0.3, "proxy": "fish_hairtail",
		"zones": {"coast": 20.0},
		"desc": "아래턱이 너무 길어서 뽀뽀를 못 한다."},
	{"id": "fish_spanish_mackerel", "name": "삼치", "min": 50.0, "max": 110.0, "price": 280, "strength": 0.6, "proxy": "fish_mackerel",
		"zones": {"coast": 14.0, "deep": 8.0, "harbor": 3.0},
		"desc": "엄청 빠르다. 성격도 급하다."},
	{"id": "fish_flounder", "name": "광어", "min": 35.0, "max": 90.0, "price": 320, "strength": 0.55, "proxy": "fish_halibut",
		"zones": {"coast": 12.0, "island": 8.0},
		"desc": "바닥에 납작 엎드려 세상을 올려다본다."},
	{"id": "fish_filefish", "name": "쥐치", "min": 15.0, "max": 30.0, "price": 130, "strength": 0.3, "proxy": "fish_red_seabream",
		"zones": {"coast": 14.0, "island": 8.0},
		"desc": "입이 작아서 미끼만 쏙쏙 빼먹는다."},
	{"id": "fish_cuttlefish", "name": "갑오징어", "min": 15.0, "max": 35.0, "price": 220, "strength": 0.35, "proxy": "fish_glow_squid",
		"zones": {"coast": 10.0, "island": 8.0},
		"desc": "기분에 따라 몸 색이 바뀐다. 지금은 화가 났다."},
	{"id": "fish_red_seabream", "name": "참돔", "min": 30.0, "max": 90.0, "price": 260, "strength": 0.65, "proxy": "",
		"zones": {"coast": 4.0, "island": 30.0, "deep": 6.0, "coral": 10.0},
		"desc": "바다의 미인. 본인도 안다."},
	{"id": "fish_black_seabream", "name": "감성돔", "min": 25.0, "max": 60.0, "price": 380, "strength": 0.6, "proxy": "fish_red_seabream",
		"zones": {"island": 18.0},
		"desc": "갯바위 낚시꾼들의 영원한 짝사랑."},
	{"id": "fish_beakperch", "name": "돌돔", "min": 25.0, "max": 60.0, "price": 520, "strength": 0.7, "proxy": "fish_red_seabream",
		"zones": {"island": 12.0},
		"desc": "줄무늬 정장 차림. 이빨로 소라를 깨 먹는다."},
	{"id": "fish_opaleye", "name": "벵에돔", "min": 20.0, "max": 50.0, "price": 300, "strength": 0.5, "proxy": "fish_red_seabream",
		"zones": {"island": 14.0},
		"desc": "눈이 파랗다. 겁이 많아 그림자만 봐도 숨는다."},
	{"id": "fish_sheepshead", "name": "혹돔", "min": 40.0, "max": 100.0, "price": 900, "strength": 0.8, "proxy": "fish_red_seabream",
		"zones": {"island": 4.0},
		"desc": "이마의 혹은 자존심이다. 만지지 마시오."},
	{"id": "fish_clownfish", "name": "흰동가리", "min": 6.0, "max": 12.0, "price": 120, "strength": 0.2, "proxy": "",
		"zones": {"coral": 30.0},
		"desc": "말미잘 집 월세를 3년째 밀렸다."},
	{"id": "fish_lionfish", "name": "쏠배감펭", "min": 20.0, "max": 38.0, "price": 220, "strength": 0.4, "proxy": "",
		"zones": {"coral": 18.0},
		"desc": "화려한 건 다 독이다. 본인 피셜."},
	{"id": "fish_parrotfish", "name": "파랑비늘돔", "min": 30.0, "max": 70.0, "price": 340, "strength": 0.5, "proxy": "fish_red_seabream",
		"zones": {"coral": 18.0},
		"desc": "산호를 갉아먹고 하얀 모래를 싼다. 해변의 절반은 이 녀석 덕분."},
	{"id": "fish_butterflyfish", "name": "나비고기", "min": 10.0, "max": 20.0, "price": 180, "strength": 0.2, "proxy": "fish_clownfish",
		"zones": {"coral": 20.0},
		"desc": "항상 짝과 다닌다. 혼자 잡히면 서운해한다."},
	{"id": "fish_moray", "name": "곰치", "min": 80.0, "max": 180.0, "price": 650, "strength": 0.75, "proxy": "fish_hairtail",
		"zones": {"coral": 8.0},
		"desc": "웃는 게 아니라 숨 쉬는 거다."},
	{"id": "fish_blue_tang", "name": "블루탱", "min": 15.0, "max": 30.0, "price": 260, "strength": 0.3, "proxy": "fish_clownfish",
		"zones": {"coral": 14.0},
		"desc": "길을 잘 잃는다. 다들 그걸 알고 있다."},
	{"id": "fish_hairtail", "name": "갈치", "min": 60.0, "max": 150.0, "price": 180, "strength": 0.45, "proxy": "",
		"zones": {"fog": 26.0, "deep": 4.0, "storm": 8.0},
		"desc": "은색 정장 차림. 안개 낀 날에만 출근한다."},
	{"id": "fish_glow_squid", "name": "발광 오징어", "min": 12.0, "max": 30.0, "price": 160, "strength": 0.35, "proxy": "",
		"zones": {"fog": 18.0, "trench": 10.0, "ice": 6.0, "beyond": 6.0},
		"desc": "스스로 빛나지만 전기세는 안 낸다."},
	{"id": "fish_monkfish", "name": "아귀", "min": 40.0, "max": 100.0, "price": 700, "strength": 0.7, "proxy": "fish_anglerfish",
		"zones": {"fog": 12.0, "trench": 8.0},
		"desc": "입이 몸의 절반. 나머지 절반은 위장."},
	{"id": "fish_ghost_anchovy", "name": "유령멸치", "min": 8.0, "max": 15.0, "price": 450, "strength": 0.2, "proxy": "fish_horse_mackerel",
		"zones": {"fog": 14.0},
		"desc": "보이다 말다 한다. 사진에 안 찍힌다는 소문."},
	{"id": "fish_seahorse", "name": "안개해마", "min": 10.0, "max": 25.0, "price": 800, "strength": 0.2, "proxy": "fish_glow_squid",
		"zones": {"fog": 6.0},
		"desc": "아빠가 알을 품는다. 안개 속에서만 나타난다."},
	{"id": "fish_tuna", "name": "참다랑어", "min": 90.0, "max": 260.0, "price": 1500, "strength": 1.0, "proxy": "",
		"zones": {"island": 1.5, "deep": 22.0, "storm": 12.0},
		"desc": "바다의 스포츠카. 연비는 최악."},
	{"id": "fish_yellowtail", "name": "방어", "min": 60.0, "max": 120.0, "price": 600, "strength": 0.75, "proxy": "fish_tuna",
		"zones": {"deep": 16.0},
		"desc": "겨울에 기름이 오른다. 지금도 오르는 중."},
	{"id": "fish_mahi", "name": "만새기", "min": 60.0, "max": 150.0, "price": 750, "strength": 0.8, "proxy": "fish_tuna",
		"zones": {"deep": 12.0},
		"desc": "잡히면 몸 색이 변한다. 신기해서 놓아주는 사람도 있다."},
	{"id": "fish_sunfish", "name": "개복치", "min": 100.0, "max": 300.0, "price": 2500, "strength": 0.5, "proxy": "fish_red_seabream",
		"zones": {"deep": 2.0},
		"desc": "세상에서 제일 잘 놀라는 물고기. 잡혀서 놀랐다."},
	{"id": "fish_marlin", "name": "청새치", "min": 180.0, "max": 400.0, "price": 2200, "strength": 1.0, "proxy": "",
		"zones": {"storm": 20.0},
		"desc": "폭풍을 즐기는 유일한 생물. 창은 장식이 아니다."},
	{"id": "fish_thunder_eel", "name": "번개장어", "min": 80.0, "max": 180.0, "price": 1800, "strength": 0.85, "proxy": "fish_hairtail",
		"zones": {"storm": 12.0},
		"desc": "만지면 찌릿하다. 고무장갑 필수."},
	{"id": "fish_swordfish", "name": "황새치", "min": 150.0, "max": 350.0, "price": 2600, "strength": 1.0, "proxy": "fish_marlin",
		"zones": {"storm": 8.0},
		"desc": "칼은 장식이 아니다. 청새치와 사이가 안 좋다."},
	{"id": "fish_flyingfish", "name": "날치", "min": 20.0, "max": 40.0, "price": 400, "strength": 0.35, "proxy": "fish_mackerel",
		"zones": {"storm": 14.0, "deep": 6.0, "beyond": 8.0},
		"desc": "폭풍 속을 날아다닌다. 갑판에 스스로 올라오기도 한다."},
	{"id": "fish_halibut", "name": "대왕 넙치", "min": 60.0, "max": 220.0, "price": 1400, "strength": 0.85, "proxy": "",
		"zones": {"ice": 28.0},
		"desc": "두 눈이 한쪽에 몰려 세상을 반만 본다. 충분하다고 한다."},
	{"id": "fish_cod", "name": "대구", "min": 50.0, "max": 120.0, "price": 700, "strength": 0.65, "proxy": "fish_rockfish",
		"zones": {"ice": 20.0},
		"desc": "입이 커서 대구. 진짜다."},
	{"id": "fish_salmon", "name": "연어", "min": 50.0, "max": 90.0, "price": 900, "strength": 0.7, "proxy": "fish_mackerel",
		"zones": {"ice": 16.0},
		"desc": "고향으로 돌아가는 길에 잠깐 들렀다."},
	{"id": "fish_icefish", "name": "얼음고기", "min": 20.0, "max": 45.0, "price": 1200, "strength": 0.4, "proxy": "fish_horse_mackerel",
		"zones": {"ice": 10.0},
		"desc": "피가 투명하다. 마음은 따뜻하다."},
	{"id": "fish_arctic_char", "name": "북극곤들매기", "min": 40.0, "max": 80.0, "price": 1100, "strength": 0.6, "proxy": "fish_mackerel",
		"zones": {"ice": 10.0, "beyond": 6.0},
		"desc": "오로라 아래에서만 배가 빨갛게 빛난다."},
	{"id": "fish_anglerfish", "name": "등불아귀", "min": 20.0, "max": 60.0, "price": 900, "strength": 0.6, "proxy": "",
		"zones": {"trench": 28.0, "fog": 5.0},
		"desc": "심연의 가로등. 웃는 얼굴이 제일 무섭다."},
	{"id": "fish_glass_octopus", "name": "유리문어", "min": 20.0, "max": 50.0, "price": 2000, "strength": 0.5, "proxy": "fish_glow_squid",
		"zones": {"trench": 12.0, "fog": 2.0},
		"desc": "속이 다 보인다. 숨길 게 없다."},
	{"id": "fish_oarfish", "name": "산갈치", "min": 200.0, "max": 600.0, "price": 3500, "strength": 0.9, "proxy": "fish_hairtail",
		"zones": {"trench": 6.0, "ice": 3.0},
		"desc": "용왕님의 심부름꾼이라는 전설이 있다."},
	{"id": "fish_coelacanth", "name": "실러캔스", "min": 100.0, "max": 190.0, "price": 5000, "strength": 0.9, "proxy": "fish_rockfish",
		"zones": {"trench": 3.0},
		"desc": "4억 년째 같은 옷을 입고 있다."},
	{"id": "fish_vampire_squid", "name": "흡혈오징어", "min": 15.0, "max": 30.0, "price": 1600, "strength": 0.4, "proxy": "fish_glow_squid",
		"zones": {"trench": 10.0},
		"desc": "이름과 달리 피는 안 마신다. 억울하다."},
	{"id": "fish_sky_ray", "name": "구름가오리", "min": 80.0, "max": 200.0, "price": 3000, "strength": 0.75, "proxy": "",
		"zones": {"beyond": 30.0},
		"desc": "물에서 낚았는데 자꾸 하늘로 날아가려 한다."},
	{"id": "fish_rainbow_wingfish", "name": "무지개날개고기", "min": 30.0, "max": 60.0, "price": 2400, "strength": 0.6, "proxy": "fish_clownfish",
		"zones": {"beyond": 18.0},
		"desc": "날개가 있는데 헤엄을 더 잘 친다."},
	{"id": "fish_moon_jelly", "name": "달빛해파리", "min": 20.0, "max": 50.0, "price": 2000, "strength": 0.2, "proxy": "fish_glow_squid",
		"zones": {"beyond": 14.0},
		"desc": "밤이 되면 달인 척한다."},
	{"id": "fish_dream_goldfish", "name": "꿈금붕어", "min": 10.0, "max": 30.0, "price": 3600, "strength": 0.4, "proxy": "fish_clownfish",
		"zones": {"beyond": 10.0},
		"desc": "잡으면 깨는 꿈을 꾼다는 이야기가 있다."},
	{"id": "fish_baby_starwhale", "name": "아기별고래", "min": 100.0, "max": 200.0, "price": 8000, "strength": 1.0, "proxy": "fish_tuna",
		"zones": {"beyond": 3.0},
		"desc": "엄마가 하늘에서 지켜보고 있다. 놓아주는 게 좋을지도."},
	{"id": "junk_boot", "name": "장화", "min": 27.0, "max": 27.0, "price": 1, "strength": 0.08, "proxy": "",
		"zones": {"harbor": 12.0, "coast": 5.0, "island": 3.0, "deep": 2.0, "fog": 6.0, "ice": 4.0},
		"desc": "한 짝뿐이다. 나머지 한 짝은 누가 신고 있을까."},
	{"id": "legend_storm_marlin", "name": "번개를 먹은 청새치", "min": 350.0, "max": 620.0, "price": 14000, "strength": 1.35, "proxy": "fish_marlin",
		"zones": {}, "desc": "폭풍이 칠 때마다 등지느러미에 번갯불이 한 줄씩 남는다."},
]

const LEGEND_ID := "legend_storm_marlin"
const BAIT_MASTER := Vector2(450, -1300)
const STARTER_WATERS := ["harbor", "coast", "island", "coral"]
const GHOST_SCHOOL_SHARE := 0.4 # Fraction of the three-star roll in the school.
const BAITS := {
	"basic": {"name": "하급 미끼", "price": 0, "tiers": [75, 20, 5, 0, 0]},
	"medium": {"name": "중급 미끼", "price": 70, "tiers": [4, 30, 64, 2, 0]},
	"high": {"name": "상급 미끼", "price": 450, "fish_needed": 2, "tiers": [0, 0, 40, 34, 26]},
	"storm": {"name": "뇌광 미끼", "price": -1},
}

## Boats the crew can own. One at a time; buying a new one replaces the old.
## fuel and stamina are minutes; tier gates the zones (ZONE_NEEDS).
## "kit" lists the galley gear on board (see FOODS "station"); "armor" is built-in
## hull reinforcement that counts toward ZONE_NEEDS.
const BOAT_ORDER: Array = ["rowboat", "motorboat", "trawler", "deepsea"]
const BOATS: Dictionary = {
	"rowboat": {"name": "나룻배", "price": 800, "tier": 1, "hold": 8, "speed": 3.0, "fuel": 0.0, "stamina": 4.0,
		"icon": "anchor", "kit": [], "armor": 0, "desc": "노를 저어 앞바다까지. 노 젓는 체력이 다하면 표류한다."},
	"motorboat": {"name": "통통배", "price": 5000, "tier": 2, "hold": 14, "speed": 6.5, "fuel": 8.0, "stamina": 0.0,
		"icon": "engine", "kit": ["board"], "armor": 0,
		"desc": "작은 엔진 배. 등대섬과 산호 여울까지. 연료 8분. 갑판에 도마가 있어 회를 떠 먹는다."},
	"trawler": {"name": "연안 어선", "price": 20000, "tier": 3, "hold": 24, "speed": 9.0, "fuel": 12.0, "stamina": 0.0,
		"icon": "helm", "kit": ["board", "burner"], "armor": 0,
		"desc": "넓은 갑판의 진짜 어선. 먼바다와 폭풍 해협까지. 연료 12분. 버너로 생선을 굽고, 밤엔 집어등이 켜진다."},
	"deepsea": {"name": "원양 어선", "price": 90000, "tier": 4, "hold": 36, "speed": 11.0, "fuel": 20.0, "stamina": 0.0,
		"icon": "big_ship", "kit": ["board", "burner", "galley", "bunk"], "armor": 2,
		"desc": "들어갈 수 있는 선실이 있는 큰 배. 조타실·주방·침실. 선체 보강 2단계 내장 — 유빙과 심연까지 바로 간다. 연료 20분."},
}

## Hunger. Fullness runs 0-100 and drains FULL_DRAIN per minute (x the activity).
const FULL_DRAIN := 6.0
## Snacks bought at the market and carried in the bag.
const SNACKS: Dictionary = {
	"kimbap": {"name": "김밥", "price": 300, "max": 3, "icon": "kimbap"},
	"cup_noodle": {"name": "컵라면", "price": 500, "max": 3, "icon": "cup_noodle"},
}
## What can be made, where. "fish" = fish used from the hold; "full" = [base, per cm, cap];
## "buffs" = [[id, seconds]]. Stations: hand (anywhere), board, burner, galley.
const FOODS: Dictionary = {
	"kimbap": {"name": "김밥", "station": "hand", "fish": 0, "snack": "kimbap", "full": [30.0, 0.0, 30.0],
		"secs": 0.0, "buffs": [], "icon": "kimbap"},
	"cup_noodle": {"name": "컵라면", "station": "burner", "fish": 0, "snack": "cup_noodle", "full": [45.0, 0.0, 45.0],
		"secs": 3.0, "buffs": [["warm", 300.0]], "icon": "cup_noodle"},
	"sashimi": {"name": "회", "station": "board", "fish": 1, "full": [10.0, 0.5, 50.0],
		"secs": 2.0, "buffs": [], "icon": "sashimi"},
	"grilled": {"name": "생선구이", "station": "burner", "fish": 1, "full": [20.0, 0.7, 70.0],
		"secs": 4.0, "buffs": [["hearty", 300.0]], "icon": "grilled_fish"},
	"stew": {"name": "매운탕", "station": "galley", "fish": 2, "full": [100.0, 0.0, 100.0],
		"secs": 6.0, "buffs": [["hearty", 480.0], ["warm", 480.0]], "icon": "stew"},
}
const FOOD_ORDER: Array = ["kimbap", "cup_noodle", "sashimi", "grilled", "stew"]
## Which stations can also do a lower station's dishes (the galley has a board and a fire).
const STATION_CAN: Dictionary = {
	"hand": ["hand"], "board": ["board"], "burner": ["burner", "board"], "galley": ["galley", "burner", "board"],
}
const STATION_NAMES: Dictionary = {"board": "도마", "burner": "버너", "galley": "주방", "bunk": "침대"}
const BUFFS: Dictionary = {
	"fresh": {"name": "신선함", "desc": "릴 감기 +10%", "icon": "sashimi"},
	"hearty": {"name": "든든함", "desc": "배고픔이 천천히", "icon": "strong"},
	"warm": {"name": "뜨끈함", "desc": "추위에 배가 덜 고프다", "icon": "chili"},
	"rested": {"name": "개운함", "desc": "체력 회복 ×1.5", "icon": "bunk"},
}
const DOCK_HOLD := 5          # the cooler you fish into from the pier
const FUEL_PRICE := 30        # per minute of fuel
const TOW_SHARE := 0.25       # of the hold's value

## What each zone needs: [boat tier, hull reinforcement level].
const ZONE_NEEDS: Dictionary = {
	"harbor": [1, 0], "coast": [1, 0], "island": [2, 0], "coral": [2, 0],
	"deep": [3, 0], "fog": [3, 0], "storm": [3, 0], "ice": [3, 1], "trench": [3, 2], "beyond": [3, 3],
}

## Variants: [id, name, chance, size x, price x]. Rolled when a fish is hooked.
const VARIANTS: Array = [
	["giant", "거대", 0.06, 1.6, 3.0],
	["gold", "황금", 0.015, 1.0, 10.0],
	["rainbow", "무지개", 0.004, 1.0, 25.0],
]
## Encyclopedia milestones: species caught -> prize money.
## A count of -1 means "every species".
const DEX_REWARDS: Array = [[10, 1000], [20, 3000], [30, 8000], [40, 20000], [-1, 50000]]


static func stars(fish: Dictionary) -> int:
	var p: int = fish["price"]
	return 1 + int(p >= 100) + int(p >= 250) + int(p >= 900) + int(p >= 2000)


## The model to show for a species: its own if generated, else its stand-in.
static func model_id(fish: Dictionary) -> String:
	if fish["id"] == LEGEND_ID:
		return LEGEND_ID
	if ResourceLoader.exists("res://assets/models/%s.glb" % fish["id"]):
		return fish["id"]
	var proxy: String = fish.get("proxy", "")
	return proxy if proxy != "" else "fish_mackerel"


static func variant(id: String) -> Array:
	for v in VARIANTS:
		if v[0] == id:
			return v
	return ["normal", "", 1.0, 1.0, 1.0]


## Land in world XZ as [min_x, min_z, max_x, max_z]. Must match harbor.gd.
const LAND_RECTS: Array = [
	[-75.0, 10.0, 75.0, 50.0],      # quay
	[-200.0, 50.0, 200.0, 310.0],   # town
	[3.4, -12.0, 7.4, 10.0],        # pier
	[-70.5, -57.0, -61.5, 13.0],    # west breakwater
	[61.5, -28.0, 70.5, 12.0],      # east breakwater
]

## Named places for the chart: [label, world x, world z]
const PLACES: Array = [
	["수산시장", -21.0, 33.0],
	["낚시점", -4.0, 32.0],
	["잔교", 5.4, -14.0],
	["등대", -66.0, -62.0],
]

static var _features: Dictionary = {}


static func zone_at(p: Vector3) -> String:
	if absf(p.x) < 62.0 and p.z > -57.0 and p.z < 12.0:
		return "harbor"
	if absf(p.x) < 200.0 and p.z >= 10.0 and p.z < 320.0:
		return "harbor"   # ashore in town
	var flat := Vector2(p.x, p.z)
	for z in RING_ZONES:
		if flat.distance_to(ZONES[z]["center"]) < ZONES[z]["radius"]:
			return z
	if flat.length() > COAST_R:
		return "deep"
	return "coast"


## How strongly each ring zone's look applies here: 1 inside, fading to 0 over
## the last stretch before its edge.
static func zone_weight(zone: String, p: Vector3) -> float:
	var d := Vector2(p.x, p.z).distance_to(ZONES[zone]["center"])
	var r: float = ZONES[zone]["radius"]
	return 1.0 - smoothstep(r - 80.0, r + 160.0, d)


static func is_land(p: Vector3) -> bool:
	for r in LAND_RECTS:
		if p.x >= r[0] and p.x <= r[2] and p.z >= r[1] and p.z <= r[3]:
			return true
	var flat := Vector2(p.x, p.z)
	if flat.distance_to(ISLAND) < ISLAND_LAND_R:
		return true
	for f in solids():
		if f["land"] and flat.distance_to(f["pos"]) < f["r"]:
			return true
	return false


static func fish_by_id(id: String) -> Dictionary:
	for f in FISH:
		if f["id"] == id:
			return f
	return {}


## Zones where the species is reasonably common, as display names.
static func zone_names(fish: Dictionary) -> String:
	if fish["id"] == LEGEND_ID:
		return "폭풍 해협"
	var names: Array[String] = []
	for z in ZONE_ORDER:
		if fish["zones"].get(z, 0.0) >= 5.0:
			names.append(ZONES[z]["name"])
	return " · ".join(names)


static func bait_water_ok(zone: String, bait: String) -> bool:
	match bait:
		"storm": return zone == "storm"
		"high": return zone not in STARTER_WATERS
	return true


## Percent per species. Divide a tier's share among the species present in this water.
static func catch_odds(zone: String, bait: String, near_ghost := false) -> Dictionary:
	if not BAITS.has(bait) or not ZONES.has(zone) or not bait_water_ok(zone, bait):
		return {}
	if bait == "storm":
		return {LEGEND_ID: 100.0}
	var tiers: Array = BAITS[bait].tiers
	var totals := PackedFloat64Array([0,0,0,0,0])
	var candidates: Array[Dictionary] = []
	for fish in FISH:
		var tier := stars(fish) - 1
		var weight: float = fish.zones.get(zone, 0.0)
		if weight > 0 and tiers[tier] > 0 and fish.id != "fish_ghost_anchovy":
			totals[tier] += weight
			candidates.append(fish)
	var available := 0.0
	for tier in tiers.size():
		if totals[tier] > 0:
			available += tiers[tier]
	var odds := {}
	for fish in candidates:
		var tier := stars(fish) - 1
		var share: float = 100.0 * tiers[tier] / available
		if tier == 2 and near_ghost and zone == "fog":
			odds["fish_ghost_anchovy"] = share * GHOST_SCHOOL_SHARE
			share *= 1.0 - GHOST_SCHOOL_SHARE
		odds[fish.id] = share * float(fish.zones[zone]) / totals[tier]
	return odds


static func pick(zone: String, rng: RandomNumberGenerator, bait := "medium", near_ghost := false) -> Dictionary:
	var odds := catch_odds(zone, bait, near_ghost)
	if odds.is_empty():
		return {}
	var index := rng.rand_weighted(PackedFloat32Array(odds.values()))
	return fish_by_id(odds.keys()[index])


## Landmarks of each zone, generated once from a fixed seed so the world, the
## boat's collisions and the chart all agree. Each: {kind, pos: Vector2, r, h, rot, land, solid}
static func features(zone: String) -> Array:
	if _features.has(zone):
		return _features[zone]
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(zone) & 0x7fffffff
	var c: Vector2 = ZONES[zone]["center"] if ZONES[zone].has("center") else Vector2.ZERO
	var rad: float = ZONES[zone].get("radius", 0.0)
	var add := func(kind: String, pos: Vector2, r: float, h: float, land: bool, solid: bool) -> void:
		out.append({"kind": kind, "pos": pos, "r": r, "h": h, "rot": rng.randf() * TAU, "land": land, "solid": solid})
	match zone:
		"coral":
			add.call("wreck", c + Vector2(60.0, 110.0), 14.0, 0.0, false, true)
			for i in 6:
				add.call("palm_islet", _scatter(rng, c, rad * 0.85, out, 40.0), rng.randf_range(12.0, 22.0), 0.0, true, true)
			for i in 46:
				add.call("coral", _scatter(rng, c, rad * 0.9, out, 6.0), rng.randf_range(3.0, 7.0), 0.0, false, false)
		"fog":
			add.call("lighthouse_islet", c + Vector2(-60.0, -40.0), 36.0, 30.0, true, true)
			add.call("ghost_ship", c + Vector2(120.0, 140.0), 20.0, 0.0, false, false)
			for i in 16:
				add.call("rock_islet", _scatter(rng, c, rad * 0.95, out, 50.0), rng.randf_range(14.0, 34.0),
					rng.randf_range(18.0, 55.0), true, true)
		"storm":
			for i in 22:
				var a := rng.randf() * TAU
				var d := rad * rng.randf_range(0.35, 1.0)
				add.call("sea_stack", c + Vector2(cos(a), sin(a)) * d, rng.randf_range(7.0, 16.0),
					rng.randf_range(35.0, 90.0), true, true)
		"ice":
			for i in 14:
				add.call("iceberg", _scatter(rng, c, rad * 0.95, out, 60.0), rng.randf_range(14.0, 36.0),
					rng.randf_range(20.0, 50.0), true, true)
			for i in 70:
				add.call("floe", _scatter(rng, c, rad, out, 12.0), rng.randf_range(5.0, 22.0), 0.0, true, true)
		"trench":
			for i in 12:
				add.call("spire", _scatter(rng, c, rad * 0.95, out, 60.0), rng.randf_range(10.0, 22.0),
					rng.randf_range(25.0, 70.0), true, true)
			for i in 7:
				add.call("tentacle", _scatter(rng, c, rad * 0.8, out, 60.0), 6.0, rng.randf_range(30.0, 55.0), false, true)
			for i in 5:
				add.call("lure", _scatter(rng, c, rad * 0.7, out, 40.0), 1.6, rng.randf_range(6.0, 10.0), false, false)
			for i in 26:
				var cl := _scatter(rng, c, rad * 0.9, out, 0.0)
				for k in 6:
					add.call("jelly", cl + Vector2(rng.randf_range(-14.0, 14.0), rng.randf_range(-14.0, 14.0)),
						rng.randf_range(0.7, 1.8), 0.0, false, false)
		"beyond":
			for i in 12:
				add.call("floating_island", _scatter(rng, c, rad * 0.95, out, 70.0), rng.randf_range(14.0, 34.0),
					rng.randf_range(30.0, 140.0), false, false)
			for i in 7:
				add.call("upfall", _scatter(rng, c, rad * 0.85, out, 60.0), rng.randf_range(3.0, 7.0), 0.0, false, false)
	_features[zone] = out
	return out


static func _scatter(rng: RandomNumberGenerator, c: Vector2, rad: float, taken: Array, gap: float) -> Vector2:
	var best := c
	for _try in 20:
		var a := rng.randf() * TAU
		var p := c + Vector2(cos(a), sin(a)) * rad * sqrt(rng.randf())
		var ok := true
		if gap > 0.0:
			for t in taken:
				if t["pos"].distance_to(p) < gap + t["r"]:
					ok = false
					break
		best = p
		if ok:
			break
	return best


## Everything the boat can run into.
static func solids() -> Array:
	var out: Array = [{"pos": BAIT_MASTER, "r": 3.3, "land": false}]
	for z in RING_ZONES:
		if z == "island":
			continue
		for f in features(z):
			if f["solid"]:
				out.append(f)
	return out
