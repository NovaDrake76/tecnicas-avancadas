class_name TerrainBand
extends Resource


## the band's name, on the debug readout.
@export var label := "Field"
## the band covers shaped heights (0 to 1, after the height curve) up to this value.
@export_range(0.0, 1.0, 0.001) var up_to := 0.6
## which of the terrain shader's four textures the band is drawn with: 0 sand, 1 field, 2 rock, 3 snow.
@export_range(0, 3) var texture_slot := 1
## multiplies the band's texture.
@export var colour := Color.WHITE
## whether the operative may walk here, and whether an item may spawn here.
@export var walkable := true
