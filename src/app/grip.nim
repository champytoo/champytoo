## How the pointer holds what is dragged.

import ../ui/[areas, mouse]

type Grip* = object
  area: Area ## of what is dragged, where it was
  x, y: int ## where the pointer took hold of it

func takeHold*(area: Area; mouse: MouseState): Grip =
  Grip(area: area, x: mouse.x - area.x, y: mouse.y - area.y)

func placeAt*(grip: Grip; mouse: MouseState): Area =
  ## Where it is when the pointer is there.
  area(mouse.x - grip.x, mouse.y - grip.y, grip.area.width, grip.area.height)

func middle*(area: Area): tuple[x, y: int] =
  ## What is below this counts when it is let go.
  (area.x + area.width div 2, area.y + area.height div 2)
