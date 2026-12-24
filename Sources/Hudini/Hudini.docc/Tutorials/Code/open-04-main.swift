import Raylib

SetConfigFlags(.msaa4xHint)
InitWindow(640, 400, "Lemonade Stand")
SetExitKey(.null)
SetTargetFPS(60)

while !WindowShouldClose() {
    BeginDrawing()
    drawWorld()
    EndDrawing()
}

CloseWindow()
