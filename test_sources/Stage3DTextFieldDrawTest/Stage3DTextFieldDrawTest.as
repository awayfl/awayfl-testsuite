package {
    import flash.display.BitmapData;
    import flash.display.Sprite;
    import flash.text.TextField;
    import flash.text.TextFormat;

    // Starling TrueTypeCompositor and Away3D signatures draw TextFields into BitmapData.
    public class Stage3DTextFieldDrawTest extends Sprite {
        public function Stage3DTextFieldDrawTest() {
            var fonts:Array = ["_sans", "Verdana", "Arial"];
            for (var i:int = 0; i < fonts.length; i++) {
                var tf:TextField = new TextField();
                tf.defaultTextFormat = new TextFormat(fonts[i], 20, 0x000000);
                tf.text = "Hello World";
                tf.width = 200; tf.height = 40;
                var bd:BitmapData = new BitmapData(200, 40, true, 0x00000000);
                bd.draw(tf);
                var opaque:int = 0, dark:int = 0;
                for (var y:int = 0; y < 40; y++) for (var x:int = 0; x < 200; x++) {
                    var p:uint = bd.getPixel32(x, y);
                    if (p >>> 24) opaque++;
                    if ((p >>> 24) && (p & 0xffffff) < 0x808080) dark++;
                }
                trace(fonts[i] + " textWidth>0=" + (tf.textWidth > 0) + " hasOpaque=" + (opaque > 0) + " hasDark=" + (dark > 0));
            }
            trace("DONE");
        }
    }
}
