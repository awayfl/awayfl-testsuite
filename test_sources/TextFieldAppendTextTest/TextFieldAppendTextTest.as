package {
    import flash.display.BitmapData;
    import flash.display.Sprite;
    import flash.display.StageAlign;
    import flash.display.StageQuality;
    import flash.display.StageScaleMode;
    import flash.text.TextField;
    import flash.text.TextFormat;
    import flash.text.TextLineMetrics;

    public class TextFieldAppendTextTest extends Sprite {
        private function stripBreaks(s:String):String {
            return s.replace(/[\r\n]+$/g, "");
        }

        private function normBreaks(s:String):String {
            return s.replace(/\r/g, "\n");
        }

        public function TextFieldAppendTextTest() {
            stage.scaleMode = StageScaleMode.NO_SCALE;
            stage.align = StageAlign.TOP_LEFT;
            stage.quality = StageQuality.LOW;

            // 1. text = "Line1\n"; appendText("Line2\n") vs text = "Line1\nLine2\n"
            var tf:TextField = new TextField();
            tf.defaultTextFormat = new TextFormat("_sans", 14, 0xFFFFFF);
            tf.width = 240;
            tf.height = 100;
            tf.text = "Line1\n";
            tf.appendText("Line2\n");

            var ref:TextField = new TextField();
            ref.defaultTextFormat = new TextFormat("_sans", 14, 0xFFFFFF);
            ref.width = 240;
            ref.height = 100;
            ref.text = "Line1\nLine2\n";

            trace("2lines numLinesMatch=" + (tf.numLines == ref.numLines));
            trace("2lines textMatch=" + (normBreaks(tf.text) == normBreaks(ref.text)));
            trace("2lines l0=" + stripBreaks(tf.getLineText(0)));
            trace("2lines l1=" + stripBreaks(tf.getLineText(1)));
            trace("2lines off0=" + tf.getLineOffset(0) + " off1Gt0=" + (tf.getLineOffset(1) > tf.getLineOffset(0)));
            var m0:TextLineMetrics = tf.getLineMetrics(0);
            var m1:TextLineMetrics = tf.getLineMetrics(1);
            trace("2lines metricsOk=" + (m0.width > 0 && m0.height > 0 && m1.width > 0 && m1.height > 0));

            // 2. Third appendText
            tf.appendText("Line3\n");
            ref.text = "Line1\nLine2\nLine3\n";
            trace("3lines numLinesMatch=" + (tf.numLines == ref.numLines));
            trace("3lines l2=" + stripBreaks(tf.getLineText(2)));

            // 3. Non-trailing newline concatenation
            var tfNoNl:TextField = new TextField();
            tfNoNl.defaultTextFormat = new TextFormat("_sans", 14, 0xFFFFFF);
            tfNoNl.width = 240;
            tfNoNl.text = "Hello ";
            tfNoNl.appendText("World");
            trace("noNl l0=" + stripBreaks(tfNoNl.getLineText(0)) + " numLines=" + tfNoNl.numLines);

            // 4. CR line breaks
            var tfCr:TextField = new TextField();
            tfCr.defaultTextFormat = new TextFormat("_sans", 14, 0xFFFFFF);
            tfCr.width = 240;
            tfCr.text = "CR1\r";
            tfCr.appendText("CR2\r");
            trace("cr l0=" + stripBreaks(tfCr.getLineText(0)) + " l1=" + stripBreaks(tfCr.getLineText(1)));

            // 5. appendText on empty TextField
            var tfEmpty:TextField = new TextField();
            tfEmpty.defaultTextFormat = new TextFormat("_sans", 14, 0xFFFFFF);
            tfEmpty.width = 240;
            tfEmpty.appendText("FromEmpty");
            trace("empty text=" + tfEmpty.text + " l0=" + stripBreaks(tfEmpty.getLineText(0)));

            // 6. text += comparison
            var tfPlus:TextField = new TextField();
            tfPlus.defaultTextFormat = new TextFormat("_sans", 14, 0xFFFFFF);
            tfPlus.width = 240;
            tfPlus.text = "Plus1\n";
            tfPlus.text += "Plus2\n";
            trace("plus l0=" + stripBreaks(tfPlus.getLineText(0)) + " l1=" + stripBreaks(tfPlus.getLineText(1)));

            // 7. Visual draw check: line 2 has pixels below line 1
            var bd:BitmapData = new BitmapData(240, 80, false, 0x000000);
            bd.draw(tf);
            var row1Px:int = 0;
            var row2Px:int = 0;
            var ySplit:int = int(m0.height) + 2;
            for (var y:int = 0; y < 80; y++) {
                for (var x:int = 0; x < 240; x++) {
                    if ((bd.getPixel(x, y) & 0xffffff) != 0) {
                        if (y < ySplit) row1Px++;
                        else if (y < ySplit * 2) row2Px++;
                    }
                }
            }
            trace("draw row1=" + (row1Px > 0) + " row2=" + (row2Px > 0));

            // Trailing breaks added by appendText stay in the layout
            var tfA:TextField = new TextField();
            tfA.width = 240;
            tfA.text = "Line1";
            tfA.appendText("\r");
            trace("appendCR numLines=" + tfA.numLines + " length=" + tfA.length);

            var tfB:TextField = new TextField();
            tfB.width = 240;
            tfB.text = "Line1";
            tfB.appendText("\n");
            trace("appendLF numLines=" + tfB.numLines + " length=" + tfB.length);

            var tfC:TextField = new TextField();
            tfC.width = 240;
            tfC.text = "a";
            tfC.appendText("b\r\n");
            trace("appendCRLF numLines=" + tfC.numLines + " length=" + tfC.length);

            var tfD:TextField = new TextField();
            tfD.width = 240;
            tfD.appendText("Q\n");
            trace("emptyAppendLF numLines=" + tfD.numLines + " length=" + tfD.length);

            // appendText is plain text, entities stay literal
            var tfE:TextField = new TextField();
            tfE.width = 240;
            tfE.text = "E1";
            tfE.appendText("&gt;E2");
            trace("entity gt text=" + tfE.text + " length=" + tfE.length + " line=" + tfE.getLineText(0));

            var tfF:TextField = new TextField();
            tfF.width = 240;
            tfF.text = "E1";
            tfF.appendText("&apos;E2");
            trace("entity apos text=" + tfF.text + " length=" + tfF.length);

            // appendText(null) / appendText(undefined) throw
            var tfN:TextField = new TextField();
            try {
                Object(tfN).appendText(null);
                trace("appendNull threw=false");
            } catch (en:Error) {
                trace("appendNull threw=true");
            }
            try {
                Object(tfN).appendText(undefined);
                trace("appendUndefined threw=false");
            } catch (eu:Error) {
                trace("appendUndefined threw=true");
            }

            trace("DONE");
        }
    }
}
