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


            try {
                var spNull:Sprite = new Sprite();
                spNull.graphics.beginShaderFill(null);
                trace("null shader no throw");
            } catch (e:Error) {
                trace("null shader id=" + e.errorID + " type=" + (e is TypeError));
            }

            var spOpen:Sprite = new Sprite();
            solid.data.color.value = [0, 0.5, 1, 1];
            spOpen.graphics.beginShaderFill(solid);
            spOpen.graphics.drawRect(0, 0, 20, 20);
            var outOpen:BitmapData = new BitmapData(24, 24, true, 0);
            outOpen.draw(spOpen);
            px("unclosed", outOpen, 10, 10);

            var spEll:Sprite = new Sprite();
            solid.data.color.value = [1, 0, 0, 1];
            spEll.graphics.beginShaderFill(solid);
            spEll.graphics.drawEllipse(2, 2, 20, 12);
            spEll.graphics.endFill();
            var outEll:BitmapData = new BitmapData(28, 20, true, 0);
            outEll.draw(spEll);
            px("ellipse center", outEll, 12, 8);
            px("ellipse outside", outEll, 1, 1);

            var spRR:Sprite = new Sprite();
            solid.data.color.value = [0, 1, 0, 1];
            spRR.graphics.beginShaderFill(solid);
            spRR.graphics.drawRoundRect(2, 2, 20, 16, 8, 8);
            spRR.graphics.endFill();
            var outRR:BitmapData = new BitmapData(28, 22, true, 0);
            outRR.draw(spRR);
            px("roundrect center", outRR, 12, 10);
            px("roundrect corner", outRR, 2, 2);

            var spRRC:Sprite = new Sprite();
            solid.data.color.value = [0, 0, 1, 1];
            spRRC.graphics.beginShaderFill(solid);
            spRRC.graphics.drawRoundRectComplex(2, 2, 20, 16, 8, 2, 2, 8);
            spRRC.graphics.endFill();
            var outRRC:BitmapData = new BitmapData(28, 22, true, 0);
            outRRC.draw(spRRC);
            px("roundrectcomplex center", outRRC, 12, 10);
            px("roundrectcomplex tl", outRRC, 3, 3);

            var wideCmds:Vector.<int> = new <int>[4, 5, 5, 5, 5];
            var wideData:Vector.<Number> = new <Number>[
                0, 0, 2, 2,
                0, 0, 18, 2,
                0, 0, 18, 18,
                0, 0, 2, 18,
                0, 0, 2, 2
            ];
            var spWide:Sprite = new Sprite();
            solid.data.color.value = [1, 1, 0, 1];
            spWide.graphics.beginShaderFill(solid);
            spWide.graphics.drawPath(wideCmds, wideData, "nonZero");
            spWide.graphics.endFill();
            var outWide:BitmapData = new BitmapData(24, 24, true, 0);
            outWide.draw(spWide);
            px("wide path", outWide, 10, 10);
            px("wide path outside", outWide, 0, 0);

            var ringCmds:Vector.<int> = new <int>[1, 2, 2, 2, 2, 1, 2, 2, 2, 2];
            var ringData:Vector.<Number> = new <Number>[
                2, 2, 30, 2, 30, 30, 2, 30, 2, 2,
                10, 10, 22, 10, 22, 22, 10, 22, 10, 10
            ];
            var spEven:Sprite = new Sprite();
            solid.data.color.value = [1, 1, 1, 1];
            spEven.graphics.beginShaderFill(solid);
            spEven.graphics.drawPath(ringCmds, ringData);
            spEven.graphics.endFill();
            var outEven:BitmapData = new BitmapData(36, 36, true, 0);
            outEven.draw(spEven);
            px("evenOdd inner", outEven, 16, 16);
            px("evenOdd ring", outEven, 6, 16);

            var spNZ:Sprite = new Sprite();
            spNZ.graphics.beginShaderFill(solid);
            spNZ.graphics.drawPath(ringCmds, ringData, "nonZero");
            spNZ.graphics.endFill();
            var outNZ:BitmapData = new BitmapData(36, 36, true, 0);
            outNZ.draw(spNZ);
            px("nonZero inner", outNZ, 16, 16);
            px("nonZero ring", outNZ, 6, 16);


            var spOverlap:Sprite = new Sprite();
            solid.data.color.value = [1, 0, 0, 1];
            spOverlap.graphics.beginShaderFill(solid);
            spOverlap.graphics.drawRect(0, 0, 30, 30);
            spOverlap.graphics.drawRect(10, 10, 30, 30);
            spOverlap.graphics.endFill();
            var outOverlap:BitmapData = new BitmapData(44, 44, true, 0);
            outOverlap.draw(spOverlap);
            px("overlap rects", outOverlap, 20, 20);
            px("overlap rect only", outOverlap, 5, 5);

            var spCircles:Sprite = new Sprite();
            solid.data.color.value = [0, 1, 0, 1];
            spCircles.graphics.beginShaderFill(solid);
            spCircles.graphics.drawCircle(20, 20, 16);
            spCircles.graphics.drawCircle(20, 20, 8);
            spCircles.graphics.endFill();
            var outCircles:BitmapData = new BitmapData(40, 40, true, 0);
            outCircles.draw(spCircles);
            px("concentric inner", outCircles, 20, 20);
            px("concentric ring", outCircles, 20, 8);

            var spOmit:Sprite = new Sprite();
            solid.data.color.value = [0, 0, 1, 1];
            spOmit.graphics.beginShaderFill(solid);
            spOmit.graphics.drawRoundRect(0, 0, 40, 30, 16);
            spOmit.graphics.endFill();
            var outOmit:BitmapData = new BitmapData(44, 34, true, 0);
            outOmit.draw(spOmit);
            px("omit ellipseHeight mid", outOmit, 20, 15);
            px("omit ellipseHeight top", outOmit, 20, 8);

            var spEllip:Sprite = new Sprite();
            solid.data.color.value = [1, 1, 0, 1];
            spEllip.graphics.beginShaderFill(solid);
            spEllip.graphics.drawRoundRect(0, 0, 40, 30, 30, 6);
            spEllip.graphics.endFill();
            var outEllip:BitmapData = new BitmapData(44, 34, true, 0);
            outEllip.draw(spEllip);
            px("elliptical 2,2", outEllip, 2, 2);
            px("elliptical 5,1", outEllip, 5, 1);
            px("elliptical 0,0", outEllip, 0, 0);
            px("elliptical center", outEllip, 20, 15);

            var spNeg:Sprite = new Sprite();
            solid.data.color.value = [1, 0, 1, 1];
            spNeg.graphics.beginShaderFill(solid);
            spNeg.graphics.drawRoundRect(40, 30, -30, -20, 8, 8);
            spNeg.graphics.endFill();
            var outNeg:BitmapData = new BitmapData(44, 34, true, 0);
            outNeg.draw(spNeg);
            px("negative corner", outNeg, 10, 10);
            px("negative center", outNeg, 25, 20);

            trace("DONE");
        }
    }
}
