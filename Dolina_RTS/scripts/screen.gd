extends CanvasLayer
const R=preload("res://scripts/rules.gd")
const Mini=preload("res://scripts/minimap.gd")
const Drag=preload("res://scripts/drag_box.gd")
const INK=Color("#ece2cc")
const MUTED=Color("#aab7a9")
const GOLD=Color("#e2ba80")
const SHADE=Color("#172422ed")
var game
var root:Control
var drag:Control
var overlay:Control
var front_panels:Array=[]
var wood:Label
var iron:Label
var stats:Label
var obj:Label
var info:Label
var detail:Label
var hint:Label
var help_hint:Label
var mini:Control
var bottom:Panel
var tower:Button
var barracks:Button
var train_btn:Button
var cancel:Button
var attack:Button
var keep:Button
var pause_btn:Button
var worker_btn:Button
var workers_brief:Label
var hovered_tree:Dictionary={}

func style(bg:Color,edge:Color=Color("#54635a"))->StyleBoxFlat:
 var s=StyleBoxFlat.new()
 s.bg_color=bg
 s.border_color=edge
 s.set_border_width_all(1)
 s.set_corner_radius_all(10)
 s.content_margin_left=12;s.content_margin_right=12;s.content_margin_top=8;s.content_margin_bottom=8
 s.shadow_color=Color("#0c171a4d")
 s.shadow_size=3
 return s

func text_at(parent:Control,s:String,at:Vector2,sz:int=19,color:Color=INK)->Label:
 var l=Label.new()
 l.text=s;l.position=at;l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 l.add_theme_color_override("font_color",color);l.add_theme_font_size_override("font_size",sz)
 parent.add_child(l)
 return l

func button_at(parent:Control,name:String,p:Vector2,sz:Vector2,cb:Callable)->Button:
 var b=Button.new()
 b.text=name;b.position=p;b.custom_minimum_size=sz
 b.focus_mode=Control.FOCUS_NONE
 b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
 b.add_theme_stylebox_override("normal",style(Color("#304038"),Color("#53645a")))
 b.add_theme_stylebox_override("hover",style(Color("#415647"),GOLD))
 b.add_theme_stylebox_override("pressed",style(Color("#222d28"),GOLD))
 b.add_theme_stylebox_override("disabled",style(Color("#26332d"),Color("#3a493e")))
 b.add_theme_font_size_override("font_size",15)
 b.add_theme_color_override("font_color",INK)
 b.pressed.connect(cb)
 parent.add_child(b)
 return b

func panel(parent:Control, p:Vector2,s:Vector2)->Panel:
 var n=Panel.new()
 n.position=p;n.size=s
 n.add_theme_stylebox_override("panel",style(SHADE))
 parent.add_child(n)
 return n

func _ready()->void:
 root=Control.new()
 add_child(root)
 root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 root.mouse_filter=Control.MOUSE_FILTER_IGNORE
 drag=Drag.new()
 drag.game=game;root.add_child(drag);drag.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 drag.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var header=panel(root,Vector2(16,16),Vector2(625,67))
 front_panels.append(header)
 text_at(header,"Д О Л И Н А",Vector2(16,11),19,GOLD)
 text_at(header,"люди  /  орки",Vector2(16,37),13,MUTED)
 wood=text_at(header,"Дерево  80",Vector2(160,20),19)
 iron=text_at(header,"Железо  0",Vector2(304,20),19)
 stats=text_at(header,"00:00",Vector2(451,20),17,MUTED)
 pause_btn=button_at(header,"II",Vector2(550,12),Vector2(59,42),func():game.toggle_pause())
 var objectives=panel(root,Vector2(16,91),Vector2(264,149))
 front_panels.append(objectives)
 text_at(objectives,"ТЕРРИТОРИИ",Vector2(15,12),15,GOLD)
 obj=text_at(objectives,"",Vector2(15,38),15,INK)
 bottom=panel(root,Vector2(16,0),Vector2(806,141))
 front_panels.append(bottom)
 bottom.anchor_top=1;bottom.anchor_bottom=1;bottom.offset_top=-157;bottom.offset_bottom=-16
 info=text_at(bottom,"Никто не выбран",Vector2(16,11),19,INK)
 workers_brief=text_at(bottom,"",Vector2(580,15),13,MUTED)
 detail=text_at(bottom,"",Vector2(16,35),14,MUTED)
 tower=button_at(bottom,"[B] Вышка",Vector2(15,65),Vector2(110,44),func():game.begin_build("tower"))
 barracks=button_at(bottom,"[N] Казарма",Vector2(134,65),Vector2(119,44),func():game.begin_build("barracks"))
 train_btn=button_at(bottom,"[T] Найм",Vector2(262,65),Vector2(113,44),func():game.request_train())
 attack=button_at(bottom,"[F] Идти с атакой",Vector2(384,65),Vector2(156,44),func():game.attack_mode=not game.attack_mode;refresh())
 keep=button_at(bottom,"[H] Удерживать",Vector2(549,65),Vector2(142,44),func():game.stop_selection("hold"))
 cancel=button_at(bottom,"Снять",Vector2(700,65),Vector2(88,44),func():
  var b=game.selected_building
  if not b.is_empty() and game.cancel_structure(b):game.selected_building={};game.say("Стройка отменена, резерв возвращён.")
  else:game.say("После закладки фундамента отмена недоступна.")
 )
 worker_btn=button_at(bottom,"[J] Рабочий",Vector2(697,65),Vector2(93,44),func():game.request_worker())
 worker_btn.hide()
 help_hint=text_at(bottom,"Камера: WASD · Зум: колесо · Выбор: ЛКМ/рамка · Приказ: ПКМ · X: стоп · Esc: пауза",Vector2(16,116),12,MUTED)
 var frame=panel(root,Vector2.ZERO,Vector2(222,218))
 frame.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
 frame.offset_left=-239;frame.offset_top=-235;frame.offset_right=-16;frame.offset_bottom=-16
 text_at(frame,"КАРТА ДОЛИНЫ",Vector2(13,9),14,GOLD)
 mini=Mini.new()
 mini.game=game
 mini.position=Vector2(12,34)
 mini.size=Vector2(199,172)
 mini.mouse_filter=Control.MOUSE_FILTER_STOP
 frame.add_child(mini)
 front_panels.append(frame)
 hint=text_at(root,"",Vector2(290,90),18,GOLD)
 hint.add_theme_color_override("font_shadow_color",Color("#111916"))
 hint.add_theme_constant_override("shadow_offset_x",2)
 hint.add_theme_constant_override("shadow_offset_y",2)
 overlay=Control.new()
 overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 overlay.mouse_filter=Control.MOUSE_FILTER_STOP
 root.add_child(overlay)

func pointer_on_panel(p:Vector2)->bool:
 if overlay.visible:return true
 for n in front_panels:
  if n.visible and n.get_global_rect().has_point(p):return true
 return false

func set_build_hint(value:String)->void:
 hint.text=value

func refresh()->void:
 if not is_instance_valid(wood) or game.points.size()<3:return
 var s=game.supplies[game.player]
 wood.text="Дерево  %d" % s.x
 iron.text="Железо  %d" % s.y
 stats.text="%02d:%02d" %[floori(game.elapsed/60.0),int(game.elapsed)%60]
 var lines=PackedStringArray()
 for c in game.points:
  var side=R.NAMES[c.owner] if c.owner>=0 else "нейтр."
  if c.contested:side="СПОРНАЯ"
  elif c.taking>=0:side="%d%%" % int(c.progress/(5.0 if c.owner<0 else 8.0)*100.0)
  lines.append("%s   %s" %[R.POINT_NAMES[c.i],side])
 for i in range(2):
  if game.hold[i]>0:lines.append("%s: %d с до победы" %[R.NAMES[i],ceili(90-game.hold[i])])
 obj.text="\n".join(lines)
 var selected=game.living_selection()
 var b=game.selected_building
 var count_workers=0
 var count_idle=0
 for u in game.units:
  if u.team==game.player and u.kind=="worker" and u.hp>0:
   count_workers+=1
   if u.job=="idle" and u.path.is_empty():count_idle+=1
 workers_brief.text="Рабочие %d/6 · свободно %d" %[count_workers,count_idle]
 var has_worker=false
 for u in selected:
  if u.kind=="worker":has_worker=true
 tower.disabled=not has_worker or game.finished
 barracks.disabled=tower.disabled
 train_btn.disabled=b.is_empty() or b.hp<=0 or not b.done or b.kind=="tower" or game.finished
 cancel.disabled=b.is_empty() or b.hp<=0 or b.done or b.progress>0
 cancel.visible=not b.is_empty() and not b.done
 worker_btn.visible=not b.is_empty() and b.hp>0 and b.kind=="hq"
 worker_btn.disabled=b.is_empty() or b.hp<=0 or b.recruit>0 or game.economy.capacity(game.player)>=6 or s.x<35 or game.finished
 attack.disabled=selected.is_empty() or game.finished
 keep.disabled=attack.disabled
 if not b.is_empty() and b.hp>0:
  info.text="%s   ·   %d/%d HP" %[R.SITES[b.kind].title,ceili(b.hp),ceili(b.max_hp)]
  detail.text="ПКМ по земле: точка сбора. Найм: 60 дерева + 20 железа." if b.kind=="barracks" else ("Рабочий [J]: 35 дерева. Резерв [T]: 2 бойца за 45 дерева с 01:15 без шахты." if b.kind=="hq" else "Дальность вышки: 19 м.")
  if not b.done:detail.text="Стройка: %d%%  ·  ПКМ рабочим по фундаменту, чтобы продолжить." % int(b.progress/float(R.SITES[b.kind].seconds)*100.0)
  if b.recruit>0:detail.text="Найм: %s · %.1f с" % ["рабочий" if b.recruit_kind=="worker" else "отряд",b.recruit]

 elif not selected.is_empty():
  var counts={"worker":0,"scout":0,"fighter":0}
  for u in selected:counts[u.kind]+=1
  info.text="Рабочие %d   ·   Разведчики %d   ·   Бойцы %d" %[counts.worker,counts.scout,counts.fighter]
  if has_worker:
   var tasks=PackedStringArray()
   for u in selected:
    if u.kind=="worker" and tasks.size()<4:
     var task=game.economy.task(u)
     if u.cargo>0 and u.resource_phase!="to_store":task+=" (груз %d)" % u.cargo
     tasks.append(task)
   detail.text="Рабочие: "+"  /  ".join(tasks)
  else:detail.text="ПКМ: приказ   /   Shift: очередь   /   H: удерживать   /   X: стоп"
 else:
  info.text="Никто не выбран"
  detail.text="ПКМ по дереву или лесопилке: рубка. ПКМ по захваченной шахте: добыча руды."
 if game.build_kind.is_empty():
  if game.attack_mode:hint.text="Режим атаки: ЛКМ по местности или цели"
  elif not hovered_tree.is_empty() and hovered_tree.stock>0:
   hint.text="Сосна · осталось %d дерева · ПКМ: рубить" % hovered_tree.stock
  else:hint.text=game.notice if game.notice_age>0 else ""
 mini.queue_redraw()

func clear_overlay()->void:
 for c in overlay.get_children():
  overlay.remove_child(c)
  c.queue_free()

func close_overlay()->void:
 overlay.hide()
 for n in front_panels:n.show()
 hint.show()

func menu_shell(title:String,subtitle:String)->Panel:
 clear_overlay();overlay.show()
 for n in front_panels:n.hide()
 hint.hide()
 var glass=ColorRect.new()
 glass.color=Color("#0e1b19b7")
 overlay.add_child(glass)
 glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var shell=panel(overlay,Vector2.ZERO,Vector2(716,402))
 shell.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
 shell.offset_left=-358;shell.offset_right=358;shell.offset_top=-201;shell.offset_bottom=201
 text_at(shell,"Д О Л И Н А     /     0.3",Vector2(32,26),16,GOLD)
 text_at(shell,title,Vector2(31,62),38,INK)
 text_at(shell,subtitle,Vector2(33,127),18,MUTED)
 return shell

func show_menu()->void:
 game.running=false
 var shell=menu_shell("Люди и орки","Одиночная стратегия  •  Долина 320 × 280 м")
 text_at(shell,"Добывай дерево и железо, строй базу, нанимай отряды.",Vector2(33,175),18)
 text_at(shell,"Выиграй контролем двух точек или разгромом штаба.",Vector2(33,206),18)
 button_at(shell,"ИГРАТЬ ЗА ЛЮДЕЙ",Vector2(33,260),Vector2(315,55),func():game.start(0))
 button_at(shell,"ИГРАТЬ ЗА ОРКОВ",Vector2(367,260),Vector2(315,55),func():game.start(1))
 text_at(shell,"Прочные постройки",Vector2(56,335),15,R.tint(0))
 text_at(shell,"Быстрый найм",Vector2(389,335),15,R.tint(1).lightened(.15))

func show_pause()->void:
 var shell=menu_shell("Пауза","Бой и экономика остановлены.")
 button_at(shell,"ПРОДОЛЖИТЬ",Vector2(33,247),Vector2(305,54),func():game.toggle_pause())
 button_at(shell,"ВЫБОР СТОРОНЫ",Vector2(367,247),Vector2(315,54),func():game.paused=false;show_menu())

func show_result(reason:String)->void:
 var title="Ничья" if game.winner<0 else ("Победа" if game.winner==game.player else "Поражение")
 var shell=menu_shell(title,reason)
 var p=game.player
 text_at(shell,"Захваты: %d   ·   Потери бойцов и рабочих: %d" %[game.captures[p],game.losses[p]],Vector2(33,173),17)
 text_at(shell,"Добыто: %d дерева и %d железа   ·   %d мин %d с" %[game.earned[p].x,game.earned[p].y,floori(game.elapsed/60.0),int(game.elapsed)%60],Vector2(33,205),17)
 button_at(shell,"ОСМОТРЕТЬ ДОЛИНУ",Vector2(33,269),Vector2(305,54),func():close_overlay())
 button_at(shell,"НОВЫЙ МАТЧ",Vector2(367,269),Vector2(315,54),func():show_menu())
