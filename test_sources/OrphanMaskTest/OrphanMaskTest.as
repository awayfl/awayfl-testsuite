package
{
   import flash.display.Bitmap;
   import flash.display.BitmapData;
   import flash.display.DisplayObject;
   import flash.display.DisplayObjectContainer;
   import flash.display.MovieClip;
   import flash.display.Shape;
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.geom.Matrix;
   import flash.geom.Point;
   import flash.text.TextField;
   import flash.text.TextFieldAutoSize;
   import flash.text.TextFormat;

   /**
    * A script mask whose parent chain never reaches the stage.
    *
    * Six panels, each a striped rectangle masked by a small L-shaped Shape:
    *  A  mask is a child of an orphaned two-level Sprite chain with
    *     translate, scale and rotate on both ancestors, set before assignment.
    *  B  as A, but the orphaned top ancestor is moved and rotated after the
    *     mask was assigned (frame 3), then everything is held static.
    *  C  control: the same mask Shape with the same local values, unparented.
    *  D  reference: the same mask Shape, unparented, given the concatenated
    *     matrix of the orphaned chain in A.
    *  E  as A, but the mid ancestor is moved and rotated after assignment
    *     (frame 3).
    *  F  as A, but the mask itself is moved after assignment (frame 3).
    *
    * Row 3 draws an off-stage source into a BitmapData, twice (frames 2-7).
    * The source's top ancestor is off-stage, translated, rotated and scaled:
    *  G  mask inside the drawn source: a timeline (clip depth) mask and
    *     its masked shape are both children of the drawn clip.
    *  H  mask outside the drawn source: the drawn Sprite holds the masked
    *     shape, the script mask is its sibling under the off-stage top.
    *  I  as G, but with a script mask inside the drawn source.
    * G and I should show an orange 120x90 rectangle at (60, 40) in the
    * bitmap (green outline), with no throw, on both draws. In H, Flash
    * places the mask by its full chain up to the off-stage top (that
    * top's translate, rotate and scale), while the source is drawn in its
    * own space, so H shows the orange content clipped to the rotated mask
    * rectangle (green outline), and no throw.
    *
    * Row 4 removes or moves a timeline (clip depth) mask by script while
    * the masked sibling still lists it. Each panel uses TimelineMaskedNamed:
    * a 120x90 mask "maskShape" placed at (60, 40) over a 260x180 sprite
    * "content" placed at (30, 20), so the mask covers (30, 20)-(150, 110)
    * of the content. The mask is removed or moved on frame 9:
    *  J  mask removed with removeChild; content stays on stage.
    *  K  mask removed with removeChild; "content" is drawn into a
    *     BitmapData on frames 10 and 11 (and once on frame 8, before the
    *     removal, for comparison; logged only).
    *  L  mask moved with addChild to another on-stage Sprite, offset by
    *     (100, 60); content stays on stage. Uses TimelineMaskedNamedSprite,
    *     where the mask is a sprite.
    * White outline: the full content. Green outline: the mask's place
    * before the change. Yellow outline (L): the mask's new place.
    * The Flash result is not checked here. A removed mask either stops
    * clipping (full orange rectangle) or keeps its last placement (orange
    * clipped to the green outline). Content that disappears, or is cut
    * anywhere else, is wrong either way.
    *
    * In a correct render A and D match. C shows only the local transform.
    * B, E and F show either the assigned composed pose (same as D, offset
    * by the panel) or a later recomposition, depending on whether later
    * moves of the orphaned chain are applied.
    */
   public class OrphanMaskTest extends Sprite
   {
      private static const PW:int = 500;
      private static const PH:int = 360;

      private var topB:Sprite;
      private var midE:Sprite;
      private var maskF:Shape;
      private var frames:int = 0;

      [Embed(source="timelineMaskClip.swf", symbol="TimelineMaskedClip")]
      private static const TimelineMaskedClip:Class;

      [Embed(source="timelineMaskClip.swf", symbol="TimelineMaskedNamed")]
      private static const TimelineMaskedNamed:Class;

      [Embed(source="timelineMaskClip.swf", symbol="TimelineMaskedNamedSprite")]
      private static const TimelineMaskedNamedSprite:Class;

      private var drawSources:Array = [];

      public function OrphanMaskTest()
      {
         makePanel(0, 0, "A  orphan chain, set before assign");
         makePanel(1, 0, "B  orphan chain, top moved after assign (frame 3)");
         makePanel(2, 0, "E  orphan chain, mid moved after assign (frame 3)");
         makePanel(0, 1, "C  control: unparented, local values only");
         makePanel(1, 1, "D  reference: unparented, composed matrix");
         makePanel(2, 1, "F  orphan chain, mask moved after assign (frame 3)");

         topB = new Sprite();
         var midB:Sprite = new Sprite();
         var maskB:Shape = makeMask();
         placeChain(topB, midB, maskB, 1, 0);
         assign(1, 0, maskB, true);

         var topA:Sprite = new Sprite();
         var midA:Sprite = new Sprite();
         var maskA:Shape = makeMask();
         placeChain(topA, midA, maskA, 0, 0);
         assign(0, 0, maskA);

         var maskC:Shape = makeMask();
         maskC.x = 55;
         maskC.y = PH + 60;
         assign(0, 1, maskC);

         var tD:Sprite = new Sprite();
         var mD:Sprite = new Sprite();
         var scratch:Shape = makeMask();
         placeChain(tD, mD, scratch, 1, 1);
         var m:Matrix = scratch.transform.matrix.clone();
         m.concat(mD.transform.matrix);
         m.concat(tD.transform.matrix);
         var maskD:Shape = makeMask();
         maskD.transform.matrix = m;
         assign(1, 1, maskD);

         var topE:Sprite = new Sprite();
         midE = new Sprite();
         var maskE:Shape = makeMask();
         placeChain(topE, midE, maskE, 2, 0);
         assign(2, 0, maskE, true);

         var topF:Sprite = new Sprite();
         var midF:Sprite = new Sprite();
         maskF = makeMask();
         placeChain(topF, midF, maskF, 2, 1);
         assign(2, 1, maskF, true);

         makeDrawPanels();
         makeRemovedMaskPanels();
         makeScaledDrawPanels();

         addEventListener(Event.ENTER_FRAME, onFrame);
      }

      private function makeDrawPanels():void
      {
         makePanel(0, 2, "G  draw: timeline mask inside source");
         makePanel(1, 2, "H  draw: script mask outside source");
         makePanel(2, 2, "I  draw: script mask inside source");

         // G: off-stage top > drawn clip > [timeline mask, masked shape]
         var topG:Sprite = offStageTop();
         var clipG:DisplayObject = new TimelineMaskedClip();
         topG.addChild(clipG);
         addDrawSource(0, clipG, true);

         // on-stage reference for G, half size
         var refG:DisplayObject = new TimelineMaskedClip();
         refG.x = 340;
         refG.y = 2 * PH + 40;
         refG.scaleX = refG.scaleY = 0.5;
         addChild(refG);

         // H: off-stage top > [drawn Sprite > masked shape, script mask]
         var topH:Sprite = offStageTop();
         var sourceH:Sprite = new Sprite();
         var contentH:Shape = drawContent();
         sourceH.addChild(contentH);
         topH.addChild(sourceH);
         var maskH:Shape = drawMask();
         topH.addChild(maskH);
         contentH.mask = maskH;
         addDrawSource(1, sourceH, false, topH.transform.matrix);

         // I: off-stage top > drawn Sprite > [masked shape, script mask]
         var topI:Sprite = offStageTop();
         var sourceI:Sprite = new Sprite();
         var contentI:Shape = drawContent();
         sourceI.addChild(contentI);
         var maskI:Shape = drawMask();
         sourceI.addChild(maskI);
         contentI.mask = maskI;
         topI.addChild(sourceI);
         addDrawSource(2, sourceI, true);
      }

      private var removedJ:MovieClip;
      private var removedK:MovieClip;
      private var removedL:MovieClip;
      private var holderL:Sprite;
      private var bmdK:BitmapData;
      private var tfK:TextField;
      private var tfL:TextField;
      private var logK:Array = [];

      private function makeRemovedMaskPanels():void
      {
         makePanel(0, 3, "J  timeline mask removed (frame 9), on stage");
         makePanel(1, 3, "K  timeline mask removed (frame 9), draw content");
         makePanel(2, 3, "L  timeline mask moved to other parent (frame 9)");

         removedJ = namedClip(0, 20, 40);
         outline(0, 20, 40, 30, 20, 60, 40);

         // K: bitmap on the left, the source clip on stage, half size,
         // on the right
         bmdK = new BitmapData(300, 200, true, 0);
         var bm:Bitmap = new Bitmap(bmdK);
         bm.x = PW + 20;
         bm.y = 3 * PH + 40;
         addChild(bm);
         outline(1, 20, 40, 0, 0, 30, 20);
         removedK = namedClip(1, 340, 40);
         removedK.scaleX = removedK.scaleY = 0.5;
         tfK = new TextField();
         tfK.autoSize = TextFieldAutoSize.LEFT;
         tfK.defaultTextFormat = new TextFormat("_sans", 12, 0xFFFFFF);
         tfK.x = PW + 16;
         tfK.y = 3 * PH + 244;
         tfK.selectable = false;
         tfK.text = "not drawn";
         addChild(tfK);

         removedL = namedClip(2, 20, 40, TimelineMaskedNamedSprite);
         holderL = new Sprite();
         holderL.x = 2 * PW + 20 + 100;
         holderL.y = 3 * PH + 40 + 60;
         addChild(holderL);
         outline(2, 20, 40, 30, 20, 60, 40, 100, 60);
         tfL = new TextField();
         tfL.autoSize = TextFieldAutoSize.LEFT;
         tfL.defaultTextFormat = new TextFormat("_sans", 12, 0xFFFFFF);
         tfL.x = 2 * PW + 16;
         tfL.y = 3 * PH + 244;
         tfL.selectable = false;
         tfL.text = "mask not moved yet";
         addChild(tfL);
      }

      private var scaledPanels:Array = [];

      private function makeScaledDrawPanels():void
      {
         makePanel(0, 4, "M  draw 2x+(30,20): off-stage sibling mask");
         makePanel(1, 4, "N  draw 2x+(30,20): off-stage sibling mask (cache)");
         addScaledDrawPanel(0, "M", false);
         addScaledDrawPanel(1, "N", true);
      }

      private function addScaledDrawPanel(col:int, tag:String, useCache:Boolean):void
      {
         var top:Sprite = new Sprite();
         top.x = 5;
         top.y = 5;
         var content:Sprite = new Sprite();
         content.graphics.beginFill(0xE07020);
         content.graphics.drawRect(0, 0, 120, 90);
         content.graphics.endFill();
         var maskShape:Shape = new Shape();
         maskShape.graphics.beginFill(0x000000);
         maskShape.graphics.drawRect(0, 0, 60, 50);
         maskShape.graphics.endFill();
         maskShape.x = 15;
         maskShape.y = 15;
         top.addChild(content);
         top.addChild(maskShape);
         content.mask = maskShape;
         content.cacheAsBitmap = useCache;

         var bmd:BitmapData = new BitmapData(300, 200, true, 0);
         var bm:Bitmap = new Bitmap(bmd);
         bm.x = col * PW + 20;
         bm.y = 4 * PH + 40;
         addChild(bm);

         // green outline at expected transformed mask rect: (70, 60, 120, 100)
         var guide:Shape = new Shape();
         guide.graphics.lineStyle(1, 0x00FF00);
         guide.graphics.drawRect(col * PW + 20 + 70, 4 * PH + 40 + 60, 120, 100);
         addChild(guide);

         var tf:TextField = new TextField();
         tf.autoSize = TextFieldAutoSize.LEFT;
         tf.defaultTextFormat = new TextFormat("_sans", 12, 0xFFFFFF);
         tf.x = col * PW + 16;
         tf.y = 4 * PH + 244;
         tf.selectable = false;
         tf.text = "not drawn";
         addChild(tf);

         scaledPanels.push({
            tag: tag,
            source: content,
            parent: top,
            bmd: bmd,
            tf: tf
         });
      }

      private function drawScaledPanel(index:int):void
      {
         var d:Object = scaledPanels[index];
         d.bmd.fillRect(d.bmd.rect, 0);
         var result:String;
         try
         {
            d.bmd.draw(d.source, new Matrix(2, 0, 0, 2, 30, 20));
            result = "ok";
         }
         catch (err:*)
         {
            result = "threw " + err;
         }
         if (d.source.parent != d.parent)
            result += ", parent changed";
         var inside:int = 0;
         var outside:int = 0;
         for (var y:int = 0; y < 200; y += 2)
            for (var x:int = 0; x < 300; x += 2)
               if ((d.bmd.getPixel32(x, y) >>> 24) > 0x80)
               {
                  if (x >= 70 && x < 190 && y >= 60 && y < 160)
                     inside++;
                  else
                     outside++;
               }
         var passed:Boolean = result == "ok" && inside == 3000 && outside == 0;
         var msg:String = "draw 2x+(30,20): " + (passed ? "PASS " : "FAIL ") + result
            + "\n  in " + inside + "/3000 out " + outside;
         d.tf.text = msg;
         trace("OM-" + d.tag + " " + msg);
      }

      private function namedClip(col:int, x:Number, y:Number, symbol:Class = null):MovieClip
      {
         var clip:MovieClip = MovieClip(new (symbol || TimelineMaskedNamed)());
         // stop, so the timeline does not place the mask again
         clip.stop();
         clip.x = col * PW + x;
         clip.y = 3 * PH + y;
         addChild(clip);
         return clip;
      }

      // white: full content at (cx, cy); green: mask at (kx, ky) before the
      // change; yellow: the mask moved by (mx, my)
      private function outline(col:int, x:Number, y:Number, cx:Number, cy:Number,
         kx:Number, ky:Number, mx:Number = 0, my:Number = 0):void
      {
         var ox:Number = col * PW + x;
         var oy:Number = 3 * PH + y;
         var s:Shape = new Shape();
         s.graphics.lineStyle(1, 0xFFFFFF);
         s.graphics.drawRect(ox + cx - 1, oy + cy - 1, 261, 181);
         s.graphics.lineStyle(1, 0x00FF00);
         s.graphics.drawRect(ox + kx, oy + ky, 120, 90);
         if (mx || my)
         {
            s.graphics.lineStyle(1, 0xFFFF00);
            s.graphics.drawRect(ox + kx + mx, oy + ky + my, 120, 90);
         }
         addChild(s);
      }

      private function changeTimelineMasks():void
      {
         removedJ.removeChild(removedJ.getChildByName("maskShape"));
         removedK.removeChild(removedK.getChildByName("maskShape"));
         holderL.addChild(removedL.getChildByName("maskShape"));
         tfL.text = "mask moved: parent " + (removedL.getChildByName("maskShape") ? "unchanged" : "changed");
      }

      private function drawK(label:String):void
      {
         bmdK.fillRect(bmdK.rect, 0);
         var result:String;
         try
         {
            bmdK.draw(removedK.getChildByName("content"));
            result = "ok";
         }
         catch (err:*)
         {
            result = "threw " + err;
         }
         // opaque samples (every 2 px) inside the mask's place in content
         // space, (30, 20)-(150, 110), in the rest of the content, and
         // outside the content
         var inMask:int = 0;
         var inContent:int = 0;
         var outside:int = 0;
         for (var y:int = 0; y < 200; y += 2)
            for (var x:int = 0; x < 300; x += 2)
               if ((bmdK.getPixel32(x, y) >>> 24) > 0x80)
               {
                  if (x >= 30 && x < 150 && y >= 20 && y < 110)
                     inMask++;
                  else if (x < 260 && y < 180)
                     inContent++;
                  else
                     outside++;
               }
         var kind:String = outside ? "other"
            : inMask == 2700 && inContent == 9000 ? "unmasked"
            : inMask == 2700 && inContent == 0 ? "clipped to mask"
            : inMask == 0 && inContent == 0 ? "empty"
            : "other";
         logK.push(label + ": " + result + ", " + kind
            + "\n  mask " + inMask + "/2700 rest " + inContent + "/9000 out " + outside);
         tfK.text = logK.join("\n");
         trace("OM-K " + logK[logK.length - 1]);
      }

      private function offStageTop():Sprite
      {
         var top:Sprite = new Sprite();
         top.x = 137;
         top.y = 53;
         top.rotation = 15;
         top.scaleX = 1.3;
         return top;
      }

      private function drawContent():Shape
      {
         var s:Shape = new Shape();
         s.graphics.beginFill(0xF28C28);
         s.graphics.drawRect(0, 0, 260, 180);
         s.graphics.endFill();
         return s;
      }

      private function drawMask():Shape
      {
         var s:Shape = new Shape();
         s.graphics.beginFill(0x000000);
         s.graphics.drawRect(60, 40, 120, 90);
         s.graphics.endFill();
         return s;
      }

      private function addDrawSource(col:int, source:DisplayObject, masked:Boolean, maskMatrix:Matrix = null):void
      {
         var bmd:BitmapData = new BitmapData(300, 200, true, 0);
         var frame:Shape = new Shape();
         frame.graphics.lineStyle(1, 0xFFFFFF);
         frame.graphics.drawRect(col * PW + 20 - 1, 2 * PH + 40 - 1, 301, 201);
         if (masked)
         {
            frame.graphics.lineStyle(1, 0x00FF00);
            frame.graphics.drawRect(col * PW + 20 + 60, 2 * PH + 40 + 40, 120, 90);
         }
         if (maskMatrix)
         {
            // the mask rectangle placed by maskMatrix, in bitmap space
            var p0:Point = maskMatrix.transformPoint(new Point(60, 40));
            var p1:Point = maskMatrix.transformPoint(new Point(180, 40));
            var p2:Point = maskMatrix.transformPoint(new Point(180, 130));
            var p3:Point = maskMatrix.transformPoint(new Point(60, 130));
            var ox:Number = col * PW + 20;
            var oy:Number = 2 * PH + 40;
            frame.graphics.lineStyle(1, 0x00FF00);
            frame.graphics.moveTo(ox + p0.x, oy + p0.y);
            frame.graphics.lineTo(ox + p1.x, oy + p1.y);
            frame.graphics.lineTo(ox + p2.x, oy + p2.y);
            frame.graphics.lineTo(ox + p3.x, oy + p3.y);
            frame.graphics.lineTo(ox + p0.x, oy + p0.y);
         }
         addChild(frame);
         var bm:Bitmap = new Bitmap(bmd);
         bm.x = col * PW + 20;
         bm.y = 2 * PH + 40;
         addChildAt(bm, getChildIndex(frame));
         var tf:TextField = new TextField();
         tf.autoSize = TextFieldAutoSize.LEFT;
         tf.defaultTextFormat = new TextFormat("_sans", 12, 0xFFFFFF);
         tf.x = col * PW + 16;
         tf.y = 2 * PH + 244;
         tf.selectable = false;
         tf.text = "not drawn";
         addChild(tf);
         drawSources.push({source: source, parent: source.parent, bmd: bmd, tf: tf, log: [], expectInside: masked ? 2700 : 0,
            maskMatrix: maskMatrix});
      }

      // Each panel draws on its own frame, H then I then G, twice. A throw
      // can leave the shared draw hierarchy dirty, so later panels in the
      // same run can fail because of an earlier one.
      private static const DRAW_ORDER:Array = [1, 2, 0];

      private function drawPanel(index:int, pass:int):void
      {
         var d:Object = drawSources[index];
         d.bmd.fillRect(d.bmd.rect, 0);
         var result:String;
         try
         {
            d.bmd.draw(d.source);
            result = "ok";
         }
         catch (err:*)
         {
            result = "threw " + err;
         }
         if (d.source.parent != d.parent)
            result += ", parent changed";
         var inside:int = 0;
         var outside:int = 0;
         if (d.maskMatrix)
         {
            // count opaque pixels inside and outside the content clipped
            // to the mask rectangle placed by maskMatrix. Samples within
            // 1.5 pixels of an edge are skipped, so antialiasing does not
            // count.
            var inv:Matrix = d.maskMatrix.clone();
            inv.invert();
            var expect:int = 0;
            var p:Point = new Point();
            for (var sy:int = 0; sy < 200; sy += 2)
               for (var sx:int = 0; sx < 300; sx += 2)
               {
                  p.x = sx + 0.5;
                  p.y = sy + 0.5;
                  var q:Point = inv.transformPoint(p);
                  var inMask:Boolean = q.x >= 60 && q.x < 180 && q.y >= 40 && q.y < 130;
                  var nearMask:Boolean = q.x > 58.5 && q.x < 181.5 && q.y > 38.5 && q.y < 131.5
                     && !(q.x > 61.5 && q.x < 178.5 && q.y > 41.5 && q.y < 128.5);
                  var inContent:Boolean = p.x < 260 && p.y < 180;
                  var nearContent:Boolean = (p.x > 258.5 && p.x < 261.5 && p.y < 181.5)
                     || (p.y > 178.5 && p.y < 181.5 && p.x < 261.5);
                  if (nearMask || nearContent)
                     continue;
                  var opaque:Boolean = (d.bmd.getPixel32(sx, sy) >>> 24) > 0x80;
                  if (inMask && inContent)
                  {
                     expect++;
                     if (opaque)
                        inside++;
                  }
                  else if (opaque)
                  {
                     outside++;
                  }
               }
            d.expectInside = expect;
         }
         else
         {
            // count opaque pixels inside and outside the expected rectangle
            countRect(d.bmd, counts);
            inside = counts[0];
            outside = counts[1];
         }
         var passed:Boolean = result == "ok" && inside == d.expectInside && outside == 0;
         d.log.push("draw " + pass + ": " + (passed ? "PASS " : "FAIL ") + result
            + "\n  in " + inside + "/" + d.expectInside + " out " + outside);
         d.tf.text = d.log.join("\n");
         trace("OM-D " + d.log[d.log.length - 1]);
      }

      private var counts:Array = [0, 0];

      private function countRect(bmd:BitmapData, out:Array):void
      {
         var inside:int = 0;
         var outside:int = 0;
         for (var y:int = 0; y < 200; y += 2)
            for (var x:int = 0; x < 300; x += 2)
               if ((bmd.getPixel32(x, y) >>> 24) > 0x80)
               {
                  if (x >= 60 && x < 180 && y >= 40 && y < 130)
                     inside++;
                  else
                     outside++;
               }
         out[0] = inside;
         out[1] = outside;
      }

      private function onFrame(e:Event):void
      {
         frames++;
         if (frames >= 2 && frames <= 7)
            drawPanel(DRAW_ORDER[(frames - 2) % 3], frames < 5 ? 1 : 2);
         if (frames == 3)
         {
            topB.x += 60;
            topB.y += 40;
            topB.rotation = -25;
            topB.scaleX = 1.2;

            midE.x += 40;
            midE.y += 20;
            midE.rotation = -15;
            midE.scaleX = 1.3;

            maskF.x += 40;
            maskF.y += 30;
            maskF.rotation = -20;
         }
         else if (frames == 8)
         {
            drawK("before removal");
         }
         else if (frames == 9)
         {
            changeTimelineMasks();
         }
         else if (frames == 10 || frames == 11)
         {
            drawK("after removal " + (frames - 9));
            // Flash only redraws changed regions, and removing a mask only
            // marks the mask's own bounds. Move each clip and back so its
            // whole area is redrawn.
            var dx:Number = frames == 10 ? 1 : -1;
            removedJ.x += dx;
            removedK.x += dx;
            removedL.x += dx;
         }
         else if (frames == 12)
         {
            drawScaledPanel(0);
            drawScaledPanel(1);
         }
         else if (frames > 12)
         {
            removeEventListener(Event.ENTER_FRAME, onFrame);
         }
      }

      private function placeChain(top:Sprite, mid:Sprite, mask:Shape, col:int, row:int):void
      {
         top.x = col * PW + 200;
         top.y = row * PH + 110;
         top.rotation = 20;
         top.scaleX = 1.5;
         mid.x = 10;
         mid.y = 30;
         mid.rotation = 25;
         mid.scaleX = 0.8;
         mid.scaleY = 0.8;
         mask.x = 15;
         top.addChild(mid);
         mid.addChild(mask);
      }

      private function assign(col:int, row:int, mask:Shape, wide:Boolean = false):void
      {
         var content:Sprite = new Sprite();
         var g:* = content.graphics;
         if (wide)
         {
            // covers the whole stage so a mask that ignores its orphaned
            // ancestors still shows somewhere
            for (var j:int = 0; j < 30; j++)
            {
               g.beginFill(j % 2 ? 0xFFFFFF : 0x38C8E8);
               g.drawRect(j * 50, 0, 50, 720);
               g.endFill();
            }
         }
         else
         {
            content.x = col * PW + 20;
            content.y = row * PH + 40;
            for (var i:int = 0; i < 12; i++)
            {
               g.beginFill(i % 2 ? 0xF2C230 : 0xE04848);
               g.drawRect(i * 38, 0, 38, 300);
               g.endFill();
            }
         }
         addChild(content);
         content.mask = mask;
      }

      private function makeMask():Shape
      {
         var s:Shape = new Shape();
         s.graphics.beginFill(0x000000);
         s.graphics.moveTo(0, 0);
         s.graphics.lineTo(50, 0);
         s.graphics.lineTo(50, 90);
         s.graphics.lineTo(150, 90);
         s.graphics.lineTo(150, 140);
         s.graphics.lineTo(0, 140);
         s.graphics.endFill();
         return s;
      }

      private function makePanel(col:int, row:int, label:String):void
      {
         var bg:Shape = new Shape();
         bg.graphics.beginFill(0x1B4F8F);
         bg.graphics.drawRect(col * PW + 8, row * PH + 6, PW - 16, PH - 12);
         bg.graphics.endFill();
         addChild(bg);

         var tf:TextField = new TextField();
         tf.autoSize = TextFieldAutoSize.LEFT;
         tf.defaultTextFormat = new TextFormat("_sans", 14, 0xFFFFFF, true);
         tf.text = label;
         tf.x = col * PW + 16;
         tf.y = row * PH + 10;
         tf.selectable = false;
         addChild(tf);
      }
   }
}
