extends Resource

@export var title := "普通房"
@export_enum("普通房 1×1", "横长房 2×1", "竖长房 1×2", "大房间 2×2") var room_type := 0
@export var enemies: Array[PackedScene]
## 与敌人列表一一对应，缺省时自动寻找空位。
@export var positions: Array[Vector2]
@export_enum("无", "随机酱料", "胡椒粉", "恢复爱心") var reward := 0
@export_range(0, 100, 1) var coins := 5
## 设为 -1 关闭受伤史莱姆配置。
@export var food_index := -1
