package
{
   import flash.display.Graphics;
   import flash.display.Shape;
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.filters.GlowFilter;
   import flash.geom.Rectangle;
   import flash.text.TextField;
   import flash.text.TextFieldAutoSize;
   import flash.text.TextFormat;

   /**
    * Isolated cases for scrollRect, including nested windows, a late
    * change of the rectangle, a script mask, cacheAsBitmap, filters,
    * and a position-only move after a cache has been built.
    *
    * Seven panels. Motion happens on frame 3; after that the stage is
    * held static so a screenshot is deterministic.
    */
   public class ScrollRectTest extends Sprite
   {
      private static const STAGE_W:int = 1000;
      private static const STAGE_H:int = 720;

      private var scrolledOnFrame3:Sprite;
      private var cachedThenMoved:Sprite;
      private var frames:int = 0;

      public function ScrollRectTest()
      {
         makePanel(0, 0, 250, 350, "1  plain scrollRect (offset 40,20)");
         makePanel(250, 0, 250, 350, "2  nested, parent scaled/rotated");
         makePanel(500, 0, 250, 350, "3  scrollRect moved on frame 3");
         makePanel(750, 0, 250, 350, "4  scrollRect + script mask");
         makePanel(0, 350, 333, 370, "5  scrollRect + cacheAsBitmap");
         makePanel(333, 350, 333, 370, "6  scrollRect + filter (object / child)");
         makePanel(666, 350, 334, 370, "7  cached scrollRect, moved on frame 3");

         buildCase1();
         buildCase2();
         buildCase3();
         buildCase4();
         buildCase5();
         buildCase6();
         buildCase7();

         addEventListener(Event.ENTER_FRAME, onFrame);
      }

      private function onFrame(e:Event):void
      {
         frames++;
         if (frames == 3)
         {
            scrolledOnFrame3.scrollRect = new Rectangle(60, 30, 140, 100);
            cachedThenMoved.x += 50;
            cachedThenMoved.y += 25;
         }
         else if (frames > 3)
         {
            removeEventListener(Event.ENTER_FRAME, onFrame);
         }
      }

      private function buildCase1():void
      {
         var s:Sprite = makeGrid(260, 220, 0xE04848, 0xF2C230);
         mark(s, 40, 20, 0x28C850);
         s.x = 20;
         s.y = 40;
         s.scrollRect = new Rectangle(40, 20, 140, 100);
         addChild(s);
         outline(s.x, s.y, 140, 100);
      }

      private function buildCase2():void
      {
         var parent:Sprite = new Sprite();
         parent.x = 330;
         parent.y = 90;
         parent.rotation = 20;
         parent.scaleX = 1.15;
         parent.scaleY = 1.15;
         // A pale fill in the parent's own space so the outer window is visible
         var bg:Shape = new Shape();
         bg.graphics.beginFill(0x8EC8F0);
         bg.graphics.drawRect(0, 0, 240, 200);
         bg.graphics.endFill();
         parent.addChild(bg);

         var child:Sprite = makeGrid(200, 160, 0x2850DC, 0xF0C828, 16);
         child.x = 30;
         child.y = 20;
         child.scrollRect = new Rectangle(20, 15, 80, 60);
         parent.addChild(child);

         parent.scrollRect = new Rectangle(10, 10, 130, 100);
         addChild(parent);
         outline(parent.x, parent.y, 130, 100, 20, 1.15, 1.15);
      }

      private function buildCase3():void
      {
         var s:Sprite = makeGrid(260, 220, 0x28B43C, 0xF7F0D0);
         mark(s, 0, 0, 0xFF2020);
         mark(s, 60, 30, 0x2050FF);
         s.x = 520;
         s.y = 40;
         // Starts at the origin (red). On frame 3 the window jumps to (60,30) (blue).
         s.scrollRect = new Rectangle(0, 0, 140, 100);
         addChild(s);
         outline(s.x, s.y, 140, 100);
         scrolledOnFrame3 = s;
      }

      private function buildCase4():void
      {
         // 4a: the same object has a scrollRect and a script mask (a circle
         // in the object's local space, a child so it follows the window offset).
         labelAt(766, 36, "4a  same object");
         var a:Sprite = makeGrid(240, 180, 0xE07020, 0xF7F0D0);
         a.x = 766;
         a.y = 54;
         a.scrollRect = new Rectangle(20, 20, 140, 90);
         var maskA:Shape = new Shape();
         maskA.graphics.beginFill(0x000000);
         maskA.graphics.drawCircle(0, 0, 52);
         // Unparented: only its own x/y apply, so place it in stage space
         // over the right half of the window.
         maskA.x = a.x + 90;
         maskA.y = a.y + 45;
         a.mask = maskA;
         addChild(a);
         outline(a.x, a.y, 140, 90);

         // 4b: a parent has the scrollRect; a child has its own script mask.
         labelAt(766, 168, "4b  mask on a child");
         var p:Sprite = new Sprite();
         p.x = 766;
         p.y = 188;
         var pbg:Sprite = makeGrid(240, 180, 0xC83870, 0xF7F0D0);
         p.addChild(pbg);
         var child:Sprite = new Sprite();
         child.graphics.beginFill(0xF2C230);
         child.graphics.drawRect(0, 0, 160, 80);
         child.graphics.endFill();
         child.x = 10;
         child.y = 20;
         var maskB:Shape = new Shape();
         maskB.graphics.beginFill(0x000000);
         maskB.graphics.moveTo(0, 0);
         maskB.graphics.lineTo(50, 0);
         maskB.graphics.lineTo(50, 50);
         maskB.graphics.lineTo(140, 50);
         maskB.graphics.lineTo(140, 80);
         maskB.graphics.lineTo(0, 80);
         maskB.graphics.endFill();
         child.addChild(maskB);
         child.mask = maskB;
         p.addChild(child);
         p.scrollRect = new Rectangle(0, 0, 150, 110);
         addChild(p);
         outline(p.x, p.y, 150, 110);
      }

      private function buildCase5():void
      {
         var s:Sprite = makeGrid(260, 220, 0xA040D0, 0xF2C230);
         mark(s, 40, 20, 0x28C850);
         s.x = 20;
         s.y = 390;
         s.scrollRect = new Rectangle(40, 20, 140, 100);
         s.cacheAsBitmap = true;
         addChild(s);
         outline(s.x, s.y, 140, 100);
      }

      private function buildCase6():void
      {
         var glow:GlowFilter = new GlowFilter(0xFFFF66, 1, 18, 18, 2, 2);

         labelAt(349, 386, "6a  filter on the object");
         var a:Sprite = makeGrid(220, 180, 0xE04848, 0x2850DC);
         a.x = 349;
         a.y = 406;
         a.scrollRect = new Rectangle(20, 20, 110, 80);
         a.filters = [glow];
         addChild(a);
         outline(a.x, a.y, 110, 80);

         labelAt(500, 386, "6b  filter on a child");
         var p:Sprite = new Sprite();
         p.x = 500;
         p.y = 406;
         var bg:Sprite = makeGrid(200, 160, 0x3A6A9A, 0xF7F0D0);
         p.addChild(bg);
         var child:Sprite = new Sprite();
         child.graphics.beginFill(0xF2C230);
         child.graphics.drawRect(0, 0, 50, 50);
         child.graphics.endFill();
         // Sits over the right/bottom edge so the glow crosses the window.
         child.x = 80;
         child.y = 50;
         child.filters = [glow];
         p.addChild(child);
         p.scrollRect = new Rectangle(0, 0, 120, 90);
         addChild(p);
         outline(p.x, p.y, 120, 90);
      }

      private function buildCase7():void
      {
         var holder:Sprite = new Sprite();
         holder.x = 686;
         holder.y = 390;
         var s:Sprite = makeGrid(260, 220, 0x2050FF, 0xF2C230);
         mark(s, 40, 20, 0x28C850);
         s.scrollRect = new Rectangle(40, 20, 140, 100);
         s.cacheAsBitmap = true;
         holder.addChild(s);
         var o:Shape = new Shape();
         o.graphics.lineStyle(1, 0xFFFFFF, 0.9);
         o.graphics.drawRect(0, 0, 140, 100);
         holder.addChild(o);
         addChild(holder);
         cachedThenMoved = holder;
      }

      private function makeGrid(w:int, h:int, c0:uint, c1:uint, cell:int = 20):Sprite
      {
         var s:Sprite = new Sprite();
         var g:Graphics = s.graphics;
         var cols:int = Math.ceil(w / cell);
         var rows:int = Math.ceil(h / cell);
         for (var r:int = 0; r < rows; r++)
         {
            for (var c:int = 0; c < cols; c++)
            {
               g.beginFill(((r + c) & 1) ? c1 : c0);
               g.drawRect(c * cell, r * cell, cell, cell);
               g.endFill();
            }
         }
         // Origin cell, always red, so a window starting at (0,0) is obvious.
         g.beginFill(0xFF2020);
         g.drawRect(0, 0, cell, cell);
         g.endFill();
         return s;
      }

      private function mark(s:Sprite, x:int, y:int, color:uint, cell:int = 20):void
      {
         s.graphics.beginFill(color);
         s.graphics.drawRect(x, y, cell, cell);
         s.graphics.endFill();
      }

      private function outline(x:Number, y:Number, w:Number, h:Number,
         rot:Number = 0, sx:Number = 1, sy:Number = 1):void
      {
         var s:Shape = new Shape();
         s.graphics.lineStyle(1, 0xFFFFFF, 0.9);
         s.graphics.drawRect(0, 0, w, h);
         s.x = x;
         s.y = y;
         s.rotation = rot;
         s.scaleX = sx;
         s.scaleY = sy;
         addChild(s);
      }

      private function makePanel(x:int, y:int, w:int, h:int, text:String):void
      {
         var bg:Shape = new Shape();
         bg.graphics.beginFill(0x1B4F8F);
         bg.graphics.drawRect(x + 6, y + 6, w - 12, h - 12);
         bg.graphics.endFill();
         addChild(bg);
         labelAt(x + 14, y + 10, text);
      }

      private function labelAt(x:Number, y:Number, text:String):void
      {
         var tf:TextField = new TextField();
         tf.autoSize = TextFieldAutoSize.LEFT;
         tf.defaultTextFormat = new TextFormat("_sans", 13, 0xFFFFFF, true);
         tf.text = text;
         tf.x = x;
         tf.y = y;
         tf.selectable = false;
         addChild(tf);
      }
   }
}
