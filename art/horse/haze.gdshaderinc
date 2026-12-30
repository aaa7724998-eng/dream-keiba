// 馬與騎師自己算霧，在 light() 裡與光一次混好。
// Compatibility 把霧與主光分兩次畫，各自換算成 sRGB 後才相加，近處的薄霧就會讓白色部位過曝。數值由 HorseVisual._haze() 取自環境
uniform vec3 fog_col = vec3(0.0);      // 線性色。在這裡標 source_color 實測不會轉換，所以由 GDScript 轉好再傳
uniform float fog_d = 0.0;
varying float haze;
