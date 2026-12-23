package
{
   import flash.display.Shape;
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.geom.Rectangle;
   import flash.text.TextField;
   import flash.text.TextFormat;

   /**
    * Isolated cases for a cache whose image is clipped by a mask:
    * an owner moving under a stationary ancestor mask, a mask on
    * the filtered object itself, a mask moving over a cached owner
    * (including a cache two or more levels down), a mask and owner
    * that sit together inside a moving cache, a cacheAsBitmap mask,
    * a change to the mask's content, and a scroll-rect clip.
    *
    * Each panel captures its viewport, forces a recache, and compares
    * pixels. A correct live cache matches the forced image. Recache
    * counts for named caches are logged by the external harness.
    */
   public class CacheMaskRecacheTest extends Sprite
   {
      public var frame:int = 0;
      public var phase:String = "init";
      public var boxes:Array;

      private var _header:TextField;
      private var _c1:CaseBox;
      private var _c2:CaseBox;
      private var _c3:CaseBox;
      private var _c4:CaseBox;
      private var _c5:CaseBox;
      private var _c6:CaseBox;
      private var _c7:CaseBox;
      private var _c8:CaseBox;
      private var _bob:int = 0;

      private static const BOB_FRAMES:int = 24;
      private static const BOB_AMP:Number = 18;
      private static const VIEW:int = 228;
      private static const RUN_FROM:int = 12;
      private static const SNAP_FRAME:int = 60;
      private static const CAP_FRAME:int = 61;
      private static const FORCE_FRAME:int = 62;
      private static const CMP_FRAME:int = 63;

      public function CacheMaskRecacheTest()
      {
         _header = new TextField();
         _header.defaultTextFormat = new TextFormat("_sans", 13, 0xffffff, true);
         _header.x = 12;
         _header.y = 6;
         _header.width = 1000;
         _header.height = 36;
         _header.selectable = false;
         _header.mouseEnabled = false;
         addChild(_header);

         _c1 = buildCase1();
         _c2 = buildCase2();
         _c3 = buildCase3();
         _c4 = buildCase4();
         _c5 = buildCase5();
         _c6 = buildCase6();
         _c7 = buildCase7();
         _c8 = buildCase8();
         boxes = [_c1, _c2, _c3, _c4, _c5, _c6, _c7, _c8];

         place(_c1, 12, 44);
         place(_c2, 266, 44);
         place(_c3, 520, 44);
         place(_c4, 774, 44);
         place(_c5, 12, 348);
         place(_c6, 266, 348);
         place(_c7, 520, 348);
         place(_c8, 774, 348);

         addEventListener(Event.ENTER_FRAME, onEnterFrame);
         updateHeader();
      }

      private function place(box:CaseBox, x:Number, y:Number):void
      {
         box.x = x;
         box.y = y;
         addChild(box);
      }

      // Owner (and its parent) move under a stationary sibling mask.
      // The cache sits on the child, one level below the masked parent.
      private function buildCase1():CaseBox
      {
         var box:CaseBox = new CaseBox("c1", "1 owner moves, mask still", VIEW, 228, true);
         box.masker = box.makeMask("c1_mask", 90, 90, false);
         box.masker.x = 70;
         box.masker.y = 70;
         box.outer = new Sprite();
         box.outer.name = "c1_holder";
         box.owner = box.makeBlock("c1_owner", 70, 70, 0xdc2828, false, true);
         box.owner.x = 0;
         box.owner.y = 0;
         box.outer.addChild(box.owner);
         box.outer.x = 40;
         box.outer.y = 20;
         box.viewport.addChild(box.masker);
         box.viewport.addChild(box.outer);
         box.outer.mask = box.masker;
         return box;
      }


      // Same pose and motion as case 1, but the mask is set on the
      // filtered owner itself (owner.mask), not on a parent container.
      // A mask on the filtered object is applied before the filter, so
      // the glow may extend past the mask. A mask on an ancestor clips
      // the already-filtered result (case 1).
      private function buildCase8():CaseBox
      {
         var box:CaseBox = new CaseBox("c8", "8 mask on filtered object", VIEW, 228, true);
         box.masker = box.makeMask("c8_mask", 90, 90, false);
         box.masker.x = 70;
         box.masker.y = 70;
         box.owner = box.makeBlock("c8_owner", 70, 70, 0xb03cdc, false, true);
         box.owner.x = 40;
         box.owner.y = 20;
         box.viewport.addChild(box.masker);
         box.viewport.addChild(box.owner);
         box.owner.mask = box.masker;
         return box;
      }

      // A sibling mask moves over a cached owner.
      private function buildCase2():CaseBox
      {
         var box:CaseBox = new CaseBox("c2", "2 mask moves over cache", VIEW, 228, true);
         box.owner = box.makeBlock("c2_owner", 90, 90, 0x28b43c, true, false);
         box.owner.x = 60;
         box.owner.y = 60;
         box.masker = box.makeMask("c2_mask", 56, 56, false);
         box.masker.x = 20;
         box.masker.y = 40;
         box.viewport.addChild(box.owner);
         box.viewport.addChild(box.masker);
         box.owner.mask = box.masker;
         return box;
      }

      // The mask is applied two (or more) levels above the cached leaf.
      private function buildCase3():CaseBox
      {
         var box:CaseBox = new CaseBox("c3", "3 mask over deep cache", VIEW, 228, true);
         box.masker = box.makeMask("c3_mask", 64, 64, false);
         box.masker.x = 20;
         box.masker.y = 50;
         var wrap:Sprite = new Sprite();
         wrap.name = "c3_wrap";
         var mid:Sprite = new Sprite();
         mid.name = "c3_mid";
         box.leaf = box.makeBlock("c3_leaf", 90, 90, 0x2850dc, true, false);
         mid.addChild(box.leaf);
         wrap.addChild(mid);
         wrap.x = 50;
         wrap.y = 50;
         box.outer = wrap;
         box.viewport.addChild(box.masker);
         box.viewport.addChild(wrap);
         wrap.mask = box.masker;
         return box;
      }

      // Mask and owner live inside a cached container that moves.
      // The outer cache should not recache: nothing moves relative
      // to anything else inside it.
      private function buildCase4():CaseBox
      {
         var box:CaseBox = new CaseBox("c4", "4 both inside moving cache", VIEW, 228, false);
         box.outer = new Sprite();
         box.outer.name = "c4_outer";
         box.masker = box.makeMask("c4_mask", 80, 80, false);
         box.masker.x = 40;
         box.masker.y = 30;
         box.owner = box.makeBlock("c4_owner", 110, 90, 0xf0c828, false, true);
         box.owner.x = 20;
         box.owner.y = 20;
         box.outer.addChild(box.masker);
         box.outer.addChild(box.owner);
         box.owner.mask = box.masker;
         box.outer.cacheAsBitmap = true;
         box.outer.x = 40;
         box.outer.y = 50;
         box.viewport.addChild(box.outer);
         return box;
      }

      // The mask itself is cacheAsBitmap (a bitmap mask).
      private function buildCase5():CaseBox
      {
         var box:CaseBox = new CaseBox("c5", "5 cacheAsBitmap mask", VIEW, 228, true);
         box.owner = box.makeBlock("c5_owner", 100, 100, 0xe86ad8, true, false);
         box.owner.x = 50;
         box.owner.y = 50;
         box.masker = box.makeMask("c5_mask", 60, 60, true);
         box.masker.x = 20;
         box.masker.y = 40;
         box.viewport.addChild(box.owner);
         box.viewport.addChild(box.masker);
         box.owner.mask = box.masker;
         return box;
      }

      // The mask's own content changes after the first cache.
      private function buildCase6():CaseBox
      {
         var box:CaseBox = new CaseBox("c6", "6 mask content changes", VIEW, 228, true);
         box.owner = box.makeBlock("c6_owner", 110, 110, 0x3ad2d2, true, false);
         box.owner.x = 50;
         box.owner.y = 50;
         box.masker = box.makeMask("c6_mask", 100, 100, false);
         box.masker.x = 50;
         box.masker.y = 50;
         box.viewport.addChild(box.owner);
         box.viewport.addChild(box.masker);
         box.owner.mask = box.masker;
         return box;
      }

      // A scroll-rect clips a cached child that then moves.
      private function buildCase7():CaseBox
      {
         var box:CaseBox = new CaseBox("c7", "7 scrollRect clips cache", VIEW, 228, true);
         box.outer = new Sprite();
         box.outer.name = "c7_holder";
         box.owner = box.makeBlock("c7_content", 90, 200, 0xff8c28, true, false);
         box.owner.x = 0;
         box.owner.y = 0;
         box.outer.addChild(box.owner);
         box.outer.x = 70;
         box.outer.y = 20;
         box.outer.scrollRect = new Rectangle(0, 0, 90, 90);
         box.viewport.addChild(box.outer);
         return box;
      }

      private function onEnterFrame(e:Event):void
      {
         frame++;
         if (frame < RUN_FROM)
            phase = "init";
         else if (frame < SNAP_FRAME)
            phase = "run";
         else if (frame < CMP_FRAME)
            phase = "snap";
         else
            phase = "compared";

         if (phase == "run" || phase == "init")
            tickMotion();

         var i:int;
         if (frame == SNAP_FRAME)
            freezeMotion();
         for (i = 0; i < boxes.length; i++)
            CaseBox(boxes[i]).updateOutline();
         if (frame == CAP_FRAME)
         {
            for (i = 0; i < boxes.length; i++)
               CaseBox(boxes[i]).captureA();
         }
         if (frame == FORCE_FRAME)
         {
            for (i = 0; i < boxes.length; i++)
               CaseBox(boxes[i]).forceRecache(CaseBox(boxes[i]).viewport);
         }
         if (frame == CMP_FRAME)
         {
            for (i = 0; i < boxes.length; i++)
               CaseBox(boxes[i]).captureAndCompare();
         }
         updateHeader();
      }

      private function tickMotion():void
      {
         var t:Number = (frame - RUN_FROM);
         if (t < 0)
            t = 0;

         // Case 1: masked holder scrolls down, then holds mid-way.
         if (frame >= RUN_FROM)
            _c1.outer.y = 20 + Math.min(t * 2.2, 70);

         // Case 8: same motion, mask is on the filtered owner itself.
         if (frame >= RUN_FROM)
            _c8.owner.y = 20 + Math.min(t * 2.2, 70);

         // Case 2: mask travels across the cached owner.
         if (frame >= RUN_FROM)
         {
            _c2.masker.x = 20 + Math.min(t * 2.4, 80);
            _c2.masker.y = 40 + Math.min(t * 1.2, 40);
         }

         // Case 3: mask travels across the deep cached leaf.
         if (frame >= RUN_FROM)
         {
            _c3.masker.x = 20 + Math.min(t * 2.4, 80);
            _c3.masker.y = 50 + Math.min(t * 1.0, 36);
         }

         // Case 4: the cached outer container bobs. Mask and owner
         // stay fixed in its local space.
         _c4.outer.y = 50 + Math.sin(_bob * Math.PI * 2 / BOB_FRAMES) * BOB_AMP;
         _bob = (_bob + 1) % BOB_FRAMES;

         // Case 5: bitmap mask travels across its owner.
         if (frame >= RUN_FROM)
         {
            _c5.masker.x = 20 + Math.min(t * 2.2, 80);
            _c5.masker.y = 40 + Math.min(t * 1.1, 40);
         }

         // Case 6: after a short settle, shrink the mask silhouette.
         if (frame == RUN_FROM + 8)
            redrawMask(_c6.masker, 46, 46);

         // Case 7: cached content scrolls under a fixed scroll rect.
         if (frame >= RUN_FROM)
            _c7.owner.y = 0 - Math.min(t * 2.4, 80);
      }

      private function freezeMotion():void
      {
         _c1.outer.y = 90;
         _c8.owner.y = 90;
         _c2.masker.x = 100;
         _c2.masker.y = 80;
         _c3.masker.x = 100;
         _c3.masker.y = 86;
         _c4.outer.y = 50;
         _c5.masker.x = 100;
         _c5.masker.y = 80;
         _c7.owner.y = -80;
      }

      private function redrawMask(masker:Sprite, w:Number, h:Number):void
      {
         var body:Shape = masker.getChildAt(0) as Shape;
         if (!body)
            return;
         body.graphics.clear();
         body.graphics.beginFill(0xffffff, 1);
         body.graphics.drawRect(0, 0, w, h);
         body.graphics.endFill();
      }

      private function updateHeader():void
      {
         var line:String = "cacheMaskRecacheTest  " + phase + "  f" + frame;
         if (phase == "compared")
         {
            var i:int;
            var nPass:int = 0;
            for (i = 0; i < boxes.length; i++)
            {
               if (CaseBox(boxes[i]).passed)
                  nPass++;
            }
            line += "  visual " + nPass + "/" + boxes.length;
         }
         _header.text = line;
      }
   }
}
