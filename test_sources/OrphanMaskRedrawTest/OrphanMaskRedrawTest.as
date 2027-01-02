package
{
   import flash.display.Bitmap;
   import flash.display.BitmapData;
   import flash.display.Shape;
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.geom.Matrix;
   import flash.text.TextField;
   import flash.text.TextFieldAutoSize;
   import flash.text.TextFormat;

   /**
    * Redraws an off-stage source with an off-stage script mask into a
    * BitmapData. Each panel draws twice and clears the bitmap between
    * draws, so only the second draw remains. Panels keep their O-Z names
    * from the OrphanMaskTest sequence.
    *
    * Row 1 draws first at identity and then at 2x+(30,20):
    *  O  off-stage sibling mask: the drawn source and the mask share an
    *     off-stage parent.
    *  P  as O, with cacheAsBitmap on the drawn source.
    *  Q  separate orphan mask tree: the mask is under its own off-stage
    *     Sprite, and the drawn source has no parent.
    *  R  as Q, with cacheAsBitmap on the drawn source.
    * The second draw should show orange clipped to (70, 60, 120, 100).
    *
    * Row 2 reverses the order: first at 2x+(30,20), then at identity.
    *  S  as O.  T  as P.  U  as Q.  V  as R.
    * The second draw should show orange clipped to (20, 20, 60, 50).
    *
    * Row 3 draws twice at identity. Between the draws the mask itself
    * moves by mask.x += 40; its parent stays where it is:
    *  W  as O.  X  as P.  Y  as Q.  Z  as R.
    * The second draw should show orange clipped to (60, 20, 60, 50).
    *
    * The baseline is AwayFL. By design, AwayFL's uncached panels
    * O, Q, S, U, W and Y follow the current mask placement. Flash Player
    * freezes those uncached off-stage masks at their first draw.
    * The cached panels P, R, T, V, X and Z match Flash Player.
    */
   public class OrphanMaskRedrawTest extends Sprite
   {
      private static const PW:int = 500;
      private static const PH:int = 360;

      private var frames:int = 0;

      public function OrphanMaskRedrawTest()
      {
         makeRedrawPanels();
         addEventListener(Event.ENTER_FRAME, onFrame);
      }

      private var redrawPanels:Array = [];

      private function makeRedrawPanels():void
      {
         makePanel(0, 0, "O  redraw identity then 2x+(30,20): sibling mask");
         makePanel(1, 0, "P  redraw identity then 2x+(30,20): sibling mask (cache)");
         makePanel(2, 0, "Q  redraw identity then 2x+(30,20): orphan mask tree");
         makePanel(3, 0, "R  redraw identity then 2x+(30,20): orphan mask tree (cache)");
         addRedrawPanel(0, "O", false, false);
         addRedrawPanel(1, "P", true, false);
         addRedrawPanel(2, "Q", false, true);
         addRedrawPanel(3, "R", true, true);

         makePanel(0, 1, "S  redraw 2x+(30,20) then identity: sibling mask");
         makePanel(1, 1, "T  redraw 2x+(30,20) then identity: sibling mask (cache)");
         makePanel(2, 1, "U  redraw 2x+(30,20) then identity: orphan mask tree");
         makePanel(3, 1, "V  redraw 2x+(30,20) then identity: orphan mask tree (cache)");
         addRedrawPanel(0, "S", false, false, true);
         addRedrawPanel(1, "T", true, false, true);
         addRedrawPanel(2, "U", false, true, true);
         addRedrawPanel(3, "V", true, true, true);

         makePanel(0, 2, "W  redraw identity, mask x +40: sibling mask");
         makePanel(1, 2, "X  redraw identity, mask x +40: sibling mask (cache)");
         makePanel(2, 2, "Y  redraw identity, mask x +40: orphan mask tree");
         makePanel(3, 2, "Z  redraw identity, mask x +40: orphan mask tree (cache)");
         addRedrawPanel(0, "W", false, false, false, true);
         addRedrawPanel(1, "X", true, false, false, true);
         addRedrawPanel(2, "Y", false, true, false, true);
         addRedrawPanel(3, "Z", true, true, false, true);
      }

      // separateTree: the mask lives under its own off-stage Sprite, not
      // as a sibling of the drawn source. Each panel draws the same
      // objects at identity, then again at 2x+(30,20), or reversed.
      // moveMask: both draws are at identity, and the mask itself moves
      // 40 pixels to the right between them.
      private function addRedrawPanel(col:int, tag:String, useCache:Boolean, separateTree:Boolean, reversed:Boolean = false, moveMask:Boolean = false):void
      {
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
         var top:Sprite = new Sprite();
         top.x = 5;
         top.y = 5;
         if (separateTree)
         {
            top.addChild(maskShape);
         }
         else
         {
            top.addChild(content);
            top.addChild(maskShape);
         }
         content.mask = maskShape;
         content.cacheAsBitmap = useCache;

         var row:int = moveMask ? 2 : (reversed ? 1 : 0);
         var bmd:BitmapData = new BitmapData(300, 200, true, 0);
         var bm:Bitmap = new Bitmap(bmd);
         bm.x = col * PW + 20;
         bm.y = row * PH + 40;
         addChild(bm);

         // green outline at the second draw's expected mask rect:
         // (70, 60, 120, 100), (20, 20, 60, 50) when reversed, or
         // (60, 20, 60, 50) when the mask moves
         var guide:Shape = new Shape();
         guide.graphics.lineStyle(1, 0x00FF00);
         if (moveMask)
            guide.graphics.drawRect(col * PW + 20 + 60, row * PH + 40 + 20, 60, 50);
         else if (reversed)
            guide.graphics.drawRect(col * PW + 20 + 20, row * PH + 40 + 20, 60, 50);
         else
            guide.graphics.drawRect(col * PW + 20 + 70, row * PH + 40 + 60, 120, 100);
         addChild(guide);

         var tf:TextField = new TextField();
         tf.autoSize = TextFieldAutoSize.LEFT;
         tf.defaultTextFormat = new TextFormat("_sans", 12, 0xFFFFFF);
         tf.x = col * PW + 16;
         tf.y = row * PH + 244;
         tf.selectable = false;
         tf.text = "not drawn";
         addChild(tf);

         redrawPanels.push({
            tag: tag,
            source: content,
            parent: content.parent,
            bmd: bmd,
            tf: tf,
            reversed: reversed,
            moveMask: moveMask,
            mask: maskShape
         });
      }

      private function drawRedrawPanel(index:int):void
      {
         var d:Object = redrawPanels[index];
         var result:String;
         try
         {
            if (d.moveMask)
            {
               d.bmd.draw(d.source, new Matrix());
               d.bmd.fillRect(d.bmd.rect, 0);
               d.mask.x += 40;
               d.bmd.draw(d.source, new Matrix());
            }
            else if (d.reversed)
            {
               d.bmd.draw(d.source, new Matrix(2, 0, 0, 2, 30, 20));
               d.bmd.fillRect(d.bmd.rect, 0);
               d.bmd.draw(d.source);
            }
            else
            {
               d.bmd.draw(d.source);
               d.bmd.fillRect(d.bmd.rect, 0);
               d.bmd.draw(d.source, new Matrix(2, 0, 0, 2, 30, 20));
            }
            result = "ok";
         }
         catch (err:*)
         {
            result = "threw " + err;
         }
         if (d.source.parent != d.parent)
            result += ", parent changed";
         var x0:int = d.reversed ? 20 : 70;
         var y0:int = d.reversed ? 20 : 60;
         var x1:int = d.reversed ? 80 : 190;
         var y1:int = d.reversed ? 70 : 160;
         var expect:int = d.reversed ? 750 : 3000;
         if (d.moveMask)
         {
            x0 = 60;
            y0 = 20;
            x1 = 120;
            y1 = 70;
            expect = 750;
         }
         var inside:int = 0;
         var outside:int = 0;
         for (var y:int = 0; y < 200; y += 2)
            for (var x:int = 0; x < 300; x += 2)
               if ((d.bmd.getPixel32(x, y) >>> 24) > 0x80)
               {
                  if (x >= x0 && x < x1 && y >= y0 && y < y1)
                     inside++;
                  else
                     outside++;
               }
         var passed:Boolean = result == "ok" && inside == expect && outside == 0;
         var order:String = d.reversed ? "2x+(30,20) then identity" : "identity then 2x+(30,20)";
         if (d.moveMask)
            order = "identity then identity, mask x +40";
         var msg:String = "redraw " + order + ": " + (passed ? "PASS " : "FAIL ") + result
            + "\n  in " + inside + "/" + expect + " out " + outside;
         d.tf.text = msg;
         trace("OM-" + d.tag + " " + msg);
      }
      private function onFrame(e:Event):void
      {
         frames++;
         if (frames >= 2 && frames <= 4)
         {
            var start:int = (frames - 2) * 4;
            for (var i:int = start; i < start + 4; i++)
               drawRedrawPanel(i);
         }
         else if (frames > 4)
         {
            removeEventListener(Event.ENTER_FRAME, onFrame);
         }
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
