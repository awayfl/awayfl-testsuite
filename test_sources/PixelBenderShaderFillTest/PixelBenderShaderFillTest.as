package {
    import flash.display.BitmapData;
    import flash.display.GraphicsEndFill;
    import flash.display.GraphicsPath;
    import flash.display.GraphicsShaderFill;
    import flash.display.IGraphicsData;
    import flash.display.Shader;
    import flash.display.Sprite;
    import flash.geom.Matrix;
    import flash.utils.ByteArray;

    public class PixelBenderShaderFillTest extends Sprite {
        [Embed(source="coord.pbj", mimeType="application/octet-stream")]
        private static const CoordPbj:Class;
        [Embed(source="solid.pbj", mimeType="application/octet-stream")]
        private static const SolidPbj:Class;

        private function px(label:String, b:BitmapData, x:int, y:int):void {
            var p:uint = b.getPixel32(x, y);
            trace(label + " a=" + ((p >>> 24) & 255) + " r=" + ((p >>> 16) & 255) + " g=" + ((p >>> 8) & 255) + " b=" + (p & 255));
        }

        public function PixelBenderShaderFillTest() {
            var coord:Shader = new Shader(new CoordPbj() as ByteArray);
            var sp:Sprite = new Sprite();
            sp.graphics.beginShaderFill(coord);
            sp.graphics.drawRect(0, 0, 4, 4);
            sp.graphics.endFill();
            var out:BitmapData = new BitmapData(8, 8, true, 0);
            out.draw(sp);
            px("rect 0,0", out, 0, 0);
            px("rect 1,0", out, 1, 0);
            px("rect 0,1", out, 0, 1);
            px("outside", out, 6, 6);

            var solid:Shader = new Shader(new SolidPbj() as ByteArray);
            solid.data.color.value = [0, 1, 0, 1];
            var sp2:Sprite = new Sprite();
            sp2.graphics.beginShaderFill(solid);
            sp2.graphics.drawRect(0, 0, 10, 10);
            solid.data.color.value = [0, 0, 1, 1];
            sp2.graphics.beginShaderFill(solid);
            sp2.graphics.drawRect(20, 0, 10, 10);
            solid.data.color.value = [1, 0, 0, 1];
            sp2.graphics.endFill();
            var out2:BitmapData = new BitmapData(40, 16, true, 0);
            out2.draw(sp2);
            px("snap first", out2, 5, 5);
            px("snap second", out2, 25, 5);

            var m:Matrix = new Matrix();
            m.translate(2, 1);
            var sp3:Sprite = new Sprite();
            sp3.graphics.beginShaderFill(coord, m);
            sp3.graphics.drawRect(0, 0, 4, 4);
            sp3.graphics.endFill();
            var out3:BitmapData = new BitmapData(8, 8, true, 0);
            out3.draw(sp3);
            px("matrix 0,0", out3, 0, 0);
            px("matrix 2,1", out3, 2, 1);

            var m2:Matrix = new Matrix();
            m2.scale(2, 2);
            var sp5:Sprite = new Sprite();
            sp5.graphics.beginShaderFill(coord, m2);
            sp5.graphics.drawRect(0, 0, 4, 4);
            sp5.graphics.endFill();
            var out5:BitmapData = new BitmapData(8, 8, true, 0);
            out5.draw(sp5);
            px("scale 0,0", out5, 0, 0);
            px("scale 1,0", out5, 1, 0);

            var sp4:Sprite = new Sprite();
            solid.data.color.value = [1, 1, 0, 1];
            var fill:GraphicsShaderFill = new GraphicsShaderFill(solid, null);
            var cmds:Vector.<int> = new <int>[1, 2, 2, 2, 2];
            var data:Vector.<Number> = new <Number>[4, 4, 20, 4, 20, 20, 4, 20, 4, 4];
            var items:Vector.<IGraphicsData> = new <IGraphicsData>[fill, new GraphicsPath(cmds, data), new GraphicsEndFill()];
            sp4.graphics.drawGraphicsData(items);
            var out4:BitmapData = new BitmapData(32, 32, true, 0);
            out4.draw(sp4);
            px("graphicsShaderFill", out4, 10, 10);
            px("graphicsShaderFill outside", out4, 1, 1);

            var tri:Sprite = new Sprite();
            solid.data.color.value = [1, 0, 1, 1];
            tri.graphics.beginShaderFill(solid);
            tri.graphics.moveTo(2, 2);
            tri.graphics.lineTo(18, 2);
            tri.graphics.lineTo(2, 18);
            tri.graphics.lineTo(2, 2);
            tri.graphics.endFill();
            var out6:BitmapData = new BitmapData(24, 24, true, 0);
            out6.draw(tri);
            px("triangle inside", out6, 4, 4);
            px("triangle outside", out6, 16, 16);

            trace("DONE");
        }
    }
}
