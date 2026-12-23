# Kitchen-Knight 项目笔记

- Godot 4.7.2（Forward Plus / Jolt Physics），2D 俯视角 Roguelite，1920×1080 canvas_items/expand。中文项目名“厨房”，根目录 C:/Users/zero/Documents/godot_project/Kitchen-Knight。
- 主场景 start_menu.tscn → rooms.tscn（11 间房：5 普通 + 商店 + 4 普通 + Boss Fish）。房间壳：normal/wide/tall/large_room.tscn，由 rooms.gd 按房间类型替换。
- 核心脚本：main_scene/rooms.gd（关卡/经济/掉落/门/商店购买）、run_hud.gd（HUD/地图/暂停/结算/调试）、player/player.gd（移动/受击/武器背包 0~7）、enemy/slime.gd（普通敌人基类）、enemy/fish_boss.gd（Boss 状态机 + 护盾 + 酱汁轨迹）。
- 组件：player/walk_wobble.gd（果冻动画复用）、combat/weapon_hit.gd（WeaponHit 资源统一伤害/击退/灼烧/减速）、combat/attack_area.gd、combat/weapon_status.gd、main_scene/utensil_door.gd、main_scene/tip_mouse.gd/.tscn（提示老鼠，复用 editable_dialogue 气泡）。
- 武器：0 菜刀、1 番茄酱、2 芥末、3 蛋黄酱、4 胡椒、5 烤面包机链锤、6 酱料加特林、7 加热菜刀。数值多在 .tscn 导出属性。
- Autoload：GameAudio（10 通道音效池，目前无真实音效绑定，只有 8 个合成占位音）、BackgroundMusic（menu=kichiku_28.mp3，gameplay=kawaii_loop.wav，shop=ミツキヨ - Blossom Tea Time.mp3，boss=monster_battle1_loop.wav，留空回退关卡音乐）、_mcp_game_helper（addons/godot_ai 调试）。
- 提示老鼠：首次打开带武器的奖励袋时，老鼠与掉落物一起从宝箱喷出，落地后复用 editable_dialogue 气泡显示提示（文本在 rooms.tscn 的 TipMouse 节点 tip_text，检查器可改）；离开房间隐藏，回来后老鼠保留、气泡不再重弹；每次运行只出现一次。气泡 EditableDialogue 绝对 z_index=20。
- 测试：tests/run_flow.gd（布局/门/商店/暂停/死亡/回菜单）、tests/fish_dash.gd（Boss 冲刺/漂移/碰撞）、tests/shop_tip.gd（商店音乐 + 提示老鼠 + 门 Y 排序）、tests/boss_intro.gd（Boss 参战演出不可跳过、播完等待按键），命令 `godot --headless --fixed-fps 60 --script res://tests/xxx.gd`。根目录 *.log 为调试产物，多数为空。注意：run_flow（解锁商店断言）与 fish_dash（第162行 heading 断言）在当前工作区基线就会失败，与 2026-12-23 的改动无关。
- Boss 参战演出：main_scene/boss_intro.gd/.tscn（CanvasLayer layer 90，ALWAYS），rooms.gd `_travel`→`_enter_with_intro` 首次进 Boss 房触发，等待 `finished` 才解除暂停。完整播放 hold_seconds（2.3s）后停在画面等待，底部「按任意键继续」提示条，按任意键/鼠标/手柄键才淡出（exit_seconds），播放中按键不生效且 skip() 为空操作。鱼场边界问题用户已确认是墙太薄，不做代码收边。
- 已知遗留：README.md 基本为空；main_scene/main_scenc.tscn 旧原型；player.tscn*.tmp、123/、123.docx、*.log 杂物；git 有大量未提交改动（含 .godot）；部分场景 UID 引用过期警告。
- 规范（AGENTS.md）：素材默认 1:1 原始像素、基础缩放保持 (1,1)；逐帧动画优先 AnimatedSprite2D+SpriteFrames，对齐用 AtlasTexture 裁透明留白。
