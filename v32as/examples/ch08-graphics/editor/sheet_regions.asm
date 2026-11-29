; begin include guard
%ifndef TEXTUREREGIONS_SHEET
%define TEXTUREREGIONS_SHEET

; include header to define region matrices
%include "DefineRegionMatrix.asm"

; define names for single regions
%define RegionShip  0
%define RegionGlow  1
%define RegionBlock  2
%define RegionGem  3
%define RegionBanner  4
%define RegionHeart  5
%define RegionTower  6
%define RegionArrow  7

; define names for first region in region matrices
%define FirstRegionOrb1  8
%define FirstRegionTile1  12

; your initialization code must call this subroutine
_define_regions_sheet:
  
  out GPU_SelectedTexture, sheet

  ; ----------------------------------
  ; define single regions

  out GPU_SelectedRegion, RegionShip
  out GPU_RegionMinX, 0
  out GPU_RegionMinY, 0
  out GPU_RegionMaxX, 31
  out GPU_RegionMaxY, 31
  out GPU_RegionHotspotX, 16
  out GPU_RegionHotspotY, 16

  out GPU_SelectedRegion, RegionGlow
  out GPU_RegionMinX, 32
  out GPU_RegionMinY, 0
  out GPU_RegionMaxX, 63
  out GPU_RegionMaxY, 31
  out GPU_RegionHotspotX, 48
  out GPU_RegionHotspotY, 16

  out GPU_SelectedRegion, RegionBlock
  out GPU_RegionMinX, 64
  out GPU_RegionMinY, 0
  out GPU_RegionMaxX, 95
  out GPU_RegionMaxY, 31
  out GPU_RegionHotspotX, 64
  out GPU_RegionHotspotY, 0

  out GPU_SelectedRegion, RegionGem
  out GPU_RegionMinX, 96
  out GPU_RegionMinY, 0
  out GPU_RegionMaxX, 127
  out GPU_RegionMaxY, 31
  out GPU_RegionHotspotX, 112
  out GPU_RegionHotspotY, 16

  out GPU_SelectedRegion, RegionBanner
  out GPU_RegionMinX, 0
  out GPU_RegionMinY, 64
  out GPU_RegionMaxX, 43
  out GPU_RegionMaxY, 87
  out GPU_RegionHotspotX, 0
  out GPU_RegionHotspotY, 64

  out GPU_SelectedRegion, RegionHeart
  out GPU_RegionMinX, 64
  out GPU_RegionMinY, 64
  out GPU_RegionMaxX, 79
  out GPU_RegionMaxY, 79
  out GPU_RegionHotspotX, 72
  out GPU_RegionHotspotY, 72

  out GPU_SelectedRegion, RegionTower
  out GPU_RegionMinX, 96
  out GPU_RegionMinY, 64
  out GPU_RegionMaxX, 119
  out GPU_RegionMaxY, 111
  out GPU_RegionHotspotX, 108
  out GPU_RegionHotspotY, 111

  out GPU_SelectedRegion, RegionArrow
  out GPU_RegionMinX, 128
  out GPU_RegionMinY, 64
  out GPU_RegionMaxX, 159
  out GPU_RegionMaxY, 79
  out GPU_RegionHotspotX, 159
  out GPU_RegionHotspotY, 72


  ; ----------------------------------
  ; define region matrices

  out GPU_SelectedRegion, FirstRegionOrb1
  mov R0, 128
  push R0
  mov R0, 0
  push R0
  mov R0, 159
  push R0
  mov R0, 31
  push R0
  mov R0, 144
  push R0
  mov R0, 16
  push R0
  mov R0, 4
  push R0
  mov R0, 1
  push R0
  mov R0, 0
  push R0
  call _define_region_matrix

  out GPU_SelectedRegion, FirstRegionTile1
  mov R0, 0
  push R0
  mov R0, 32
  push R0
  mov R0, 15
  push R0
  mov R0, 47
  push R0
  mov R0, 0
  push R0
  mov R0, 32
  push R0
  mov R0, 8
  push R0
  mov R0, 1
  push R0
  mov R0, 0
  push R0
  call _define_region_matrix


  ; finished, go back
  ret

; end include guard
%endif
