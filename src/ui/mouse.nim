## The mouse, on the picture of 640x480.

type
  MouseButton* = enum
    leftButton, rightButton
  MouseState* = object
    x*, y*: int
    buttons*: set[MouseButton]

func restingMouse*(): MouseState = MouseState(x: 320, y: 240)
  ## Where the mouse is before anybody moves it.
