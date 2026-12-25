package {
    import flash.display.BitmapData;
    import flash.display.Shader;
    import flash.display.Sprite;
    import flash.filters.BevelFilter;
    import flash.filters.BlurFilter;
    import flash.filters.ColorMatrixFilter;
    import flash.filters.ConvolutionFilter;
    import flash.filters.DisplacementMapFilter;
    import flash.filters.DropShadowFilter;
    import flash.filters.GlowFilter;
    import flash.filters.GradientGlowFilter;
    import flash.filters.ShaderFilter;
    import flash.geom.Point;
    import flash.geom.Rectangle;
    import flash.utils.ByteArray;

    public class BitmapDataGenerateFilterRectTest extends Sprite {
        [Embed(source="tint_shift.pbj", mimeType="application/octet-stream")]
        private static const TintPbj:Class;

        private function show(label:String, r:Rectangle):void {
            if (r == null) {
                trace(label + " null");
            } else {
                trace(label + " " + r.x + "," + r.y + "," + r.width + "," + r.height);
            }
        }

        public function BitmapDataGenerateFilterRectTest() {
            var bmd:BitmapData = new BitmapData(40, 30, true, 0);
            var src:Rectangle = new Rectangle(2, 3, 10, 8);

            show("blur 4,6", bmd.generateFilterRect(src, new BlurFilter(4, 6, 1)));
            show("blur 4.2,1.1", bmd.generateFilterRect(src, new BlurFilter(4.2, 1.1, 1)));
            show("blur 0,0", bmd.generateFilterRect(src, new BlurFilter(0, 0, 1)));
            show("glow 4,6", bmd.generateFilterRect(src, new GlowFilter(0xff0000, 1, 4, 6, 2, 1, false, false)));
            show("glow inner", bmd.generateFilterRect(src, new GlowFilter(0xff0000, 1, 4, 6, 2, 1, true, false)));
            show("drop dist10 angle0", bmd.generateFilterRect(src, new DropShadowFilter(10, 0, 0, 1, 4, 4, 1, 1, false, false)));
            show("drop dist10 angle90", bmd.generateFilterRect(src, new DropShadowFilter(10, 90, 0, 1, 4, 4, 1, 1, false, false)));
            show("drop dist10 angle45", bmd.generateFilterRect(src, new DropShadowFilter(10, 45, 0, 1, 4, 6, 1, 1, false, false)));
            show("drop inner", bmd.generateFilterRect(src, new DropShadowFilter(10, 0, 0, 1, 4, 4, 1, 1, true, false)));
            show("bevel dist4 angle45", bmd.generateFilterRect(src, new BevelFilter(4, 45, 0xffffff, 1, 0, 1, 4, 4, 1)));
            show("bevel dist0", bmd.generateFilterRect(src, new BevelFilter(0, 45, 0xffffff, 1, 0, 1, 2, 2, 1)));
            var conv:ConvolutionFilter = new ConvolutionFilter(3, 3, [0,0,0, 0,1,0, 0,0,0]);
            show("convolution 3x3", bmd.generateFilterRect(src, conv));
            var conv5:ConvolutionFilter = new ConvolutionFilter(5, 3, [0,0,0,0,0, 0,0,0,0,0, 0,0,1,0,0]);
            show("convolution 5x3", bmd.generateFilterRect(src, conv5));
            var map:BitmapData = new BitmapData(10, 8, false, 0);
            show("displacement", bmd.generateFilterRect(src, new DisplacementMapFilter(map, new Point(), 1, 1, 10, 10)));
            show("colormatrix", bmd.generateFilterRect(src, new ColorMatrixFilter()));

            var sh:Shader = new Shader(new TintPbj() as ByteArray);
            var sf:ShaderFilter = new ShaderFilter(sh);
            show("shader default", bmd.generateFilterRect(src, sf));
            sf.leftExtension = 2;
            sf.topExtension = 3;
            sf.rightExtension = 4;
            sf.bottomExtension = 5;
            show("shader ext 2,3,4,5", bmd.generateFilterRect(src, sf));

            show("full rect blur", bmd.generateFilterRect(bmd.rect, new BlurFilter(2, 2, 1)));

            var big:BitmapData = new BitmapData(50, 40, true, 0);
            var dispSrc:Rectangle = new Rectangle(10, 10, 20, 20);
            var mapA:BitmapData = new BitmapData(8, 8, true, 0x80808080);
            show("disp semi 80808080", big.generateFilterRect(dispSrc, new DisplacementMapFilter(mapA, new Point(0, 0), 1, 2, 20, 20, "color")));
            var mapB:BitmapData = new BitmapData(8, 8, true, 0x80404040);
            show("disp semi 80404040", big.generateFilterRect(dispSrc, new DisplacementMapFilter(mapB, new Point(0, 0), 1, 2, 20, 20, "color")));

            show("gradient glow inner", big.generateFilterRect(new Rectangle(0, 0, 50, 40), new GradientGlowFilter(10, 0, [0xff0000, 0x00ff00], [1, 1], [0, 255], 4, 4, 1, 1, "inner")));
            show("gradient glow outer", big.generateFilterRect(new Rectangle(0, 0, 50, 40), new GradientGlowFilter(10, 0, [0xff0000, 0x00ff00], [1, 1], [0, 255], 4, 4, 1, 1, "outer")));

            trace("DONE");
        }
    }
}
