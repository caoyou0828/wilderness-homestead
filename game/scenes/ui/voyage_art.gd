extends RefCounted
## 日志封画、海图与南港小船共用像素剪影。局部原点分别在船底和塔基。
const INK := Color("#242037")
const BRASS := Color("#edaa53")
const GLOW := Color("#ffef9b")
const MINT := Color("#81f4df")

static func box(c: CanvasItem,x: float,y: float,w: float,h: float,col: Color) -> void:
	c.draw_rect(Rect2(roundf(x),roundf(y),w,h),col)

static func halo(c: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	c.draw_texture_rect(ArtDB.get_glow(),Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2),false,col)

static func boat(c: CanvasItem, p: Vector2, elapsed: float, lit := false, golden := false) -> void:
	var x := roundf(p.x)
	var y := roundf(p.y + 1.25*sin(elapsed*2.4))
	for i in 3:
		box(c,x-23+sin(elapsed+i)*3+i*6,y+i*3,46-i*12,2,Color("#77e7e8a0"))
	box(c,x-2,y-43,3,39,INK)
	box(c,x-1,y-42,1,39,BRASS)
	box(c,x-1,y-44,13,5,Color("#129191") if golden else Color("#fa6448"))
	box(c,x+8,y-43,7,2,MINT if golden else Color("#ff9b4b"))
	for i in 14:
		var aft := Color("#b7dce4") if i>10 else Color("#fff1c3")
		var fore := Color("#f2af70") if i in [8,9] else Color("#ffddb0")
		if golden:
			aft = Color("#e58623") if i>10 else Color("#ffd43b")
			fore = Color("#ffed79") if i in [2,3,11] else Color("#ffb22c")
		box(c,x-4-i,y-36+i*2,2+i,2,INK)
		box(c,x-3-i,y-36+i*2,1+i,2,aft)
		box(c,x+2,y-35+i*2,2+i,2,INK)
		box(c,x+2,y-35+i*2,1+i,2,fore)
	if golden:
		box(c,x-8,y-24,2,9,Color("#a8491b"))
		box(c,x-10,y-21,6,3,Color("#a8491b"))
		box(c,x-8,y-21,2,3,GLOW)
		box(c,x+5,y-19,2,4,GLOW)
		box(c,x+4,y-18,4,2,GLOW)
	for i in 5:
		box(c,x-22+2*i,y-9+i*2,44-4*i,2,INK)
		if i in [1,2,3]:
			box(c,x-20+2*i,y-9+i*2,40-4*i,2,Color("#b86538") if i>1 else BRASS)
	box(c,x+14,y-12,5,4,INK)
	box(c,x+15,y-12,3,3,GLOW)
	if lit:
		halo(c,Vector2(x+16,y-10),18,Color("#ffe472cd"))

static func tower(c: CanvasItem, p: Vector2, lit: bool, t: float) -> void:
	var x := p.x
	var y := p.y
	for i in 3:
		box(c,x-17+i*3,y-i*3,34-i*6,4,INK)
		box(c,x-14+i*3,y-i*3,24-i*6,2,Color("#65748a"))
	for i in 4:
		box(c,x-7-i,y-29+i*6,14+i*2,6,INK)
		box(c,x-5-i,y-29+i*6,10+i*2,6,Color("#dd6347") if i==1 else Color("#ffe5a5"))
		box(c,x+1,y-29+i*6,4+i,6,Color("#ab4d47") if i==1 else Color("#d7946b"))
	box(c,x-3,y-13,5,8,INK)
	box(c,x-9,y-32,18,4,INK)
	box(c,x-7,y-42,14,10,INK)
	box(c,x-5,y-40,10,8,GLOW if lit else Color("#517a8e"))
	box(c,x-1,y-40,2,8,BRASS if lit else INK)
	for i in 4:
		box(c,x-9+i*2,y-44-i*2,18-i*4,2,Color("#c44f45") if i>0 else INK)
	if lit:
		halo(c,Vector2(x,y-36),29+sin(t*2)*3,Color("#ffe078d0"))

static func banner(c: CanvasItem, rect: Rect2, t: float, ready: bool, golden := false) -> void:
	var x := rect.position.x
	var y := rect.position.y
	var w := rect.size.x
	var h := rect.size.y
	var sea := floorf(h*0.63)
	for i in 12:
		box(c,x,y+i*sea/12,w,ceilf(sea/12)+1,Color("#313555").lerp(Color("#ef976f"),i/11.0))
	var sun := Vector2(x+w*0.35,y+sea-20)
	halo(c,sun,58,Color("#ffdf9882"))
	c.draw_circle(sun,17,GLOW)
	for i in 18:
		box(c,x+posmod(i*139, int(w-60)),y+9+(i*17)%40,8+(i*11)%42,2,Color("#ffdfb054"))
	for band in 2:
		for j in ceili(w/4):
			var k := j*4.0/w
			var ridge := pow(absf(k-0.41),1.4)*(56+sin(k*22+band)*28+sin(k*73)*9)
			var peak := roundf(maxf(3, ridge*(1.8-band*0.6)+8-band*7))
			box(c,x+j*4,y+sea-peak,minf(4,w-j*4),peak+1,Color("#895675") if band==0 else Color("#453855"))
	for i in 8:
		box(c,x,y+sea+i*(h-sea)/8,w,ceilf((h-sea)/8),Color("#457486").lerp(Color("#182f49"),i/7.0))
	for i in 56:
		var seed_bits := hash(i+657)
		var xx := x+12+posmod(seed_bits,int(w-52))+sin(t*1.5+i)*5
		var yy := y+sea+1+posmod(seed_bits >> 13,int(h-sea-4))
		box(c,xx,yy,4+i%18,2,Color("#78d3d85a"))
	for i in 14:
		var shimmer := sin(t*2+i*4.5)
		var span := 5+(i*7)%19
		var offset := ((i*17)%27-13)*(0.55+i*0.064)
		box(c,sun.x+offset-span*0.5+shimmer*4,y+sea+2+i*3.7,span,2,Color("#ffdc94d0") if i<7 else Color("#ffb65d9c"))
	for i in 3:
		var at := Vector2(x+w*0.51+i*18,y+28+(i%2)*8)
		box(c,at.x,at.y,4,2,INK)
		box(c,at.x+4,at.y+2,3,2,INK)
		box(c,at.x+7,at.y,4,2,INK)
	var cliff := Vector2(x+w*0.79,y+sea-12)
	for i in 8:
		box(c,cliff.x-14-i*4,cliff.y+3*i,30+i*10,3,INK)
	tower(c,cliff,ready,t)
	boat(c,Vector2(x+w*0.44+4*sin(t*0.6),y+h-17),t,true,golden)

static func reef(c: CanvasItem,p: Vector2) -> void:
	for i in 3:
		var x := p.x-13+i*12
		var y := p.y+6+(i%2)*4
		var tall := 6 if i!=1 else 11
		for j in tall:
			box(c,x-tall+j,y-j*2,(tall-j)*2+2,2,INK)
			box(c,x-tall+j+1,y-j*2,tall-j,2,Color("#626987") if j<tall-2 else Color("#96b0bc"))
		box(c,x-10,y+2,18,2,Color("#63c0c8"))

static func buoy(c: CanvasItem,p: Vector2,lit: bool,t: float) -> void:
	var x := p.x
	var y := p.y+roundf(1.5*sin(t*2+p.x))
	var color := MINT if lit else BRASS
	box(c,x-12,y+8,24,3,INK)
	box(c,x-9,y+5,18,4,color)
	box(c,x-5,y-11,10,16,INK)
	box(c,x-3,y-8,6,10,color if lit else Color("#994e37"))
	box(c,x-7,y-13,14,3,color)
	box(c,x-2,y-17,4,4,color)
	if lit:
		halo(c,Vector2(x,y-4),25,MINT)
		box(c,x-2,y-7,4,8,Color.WHITE)
	else:
		box(c,x-6,y-26,12,2,GLOW)
		box(c,x-4,y-24,8,2,GLOW)
		box(c,x-2,y-22,4,2,GLOW)
