ScreenSalvage CX     /     0.3.1 preview

For a 15-inch Apple silicon MacBook Air with a 2880 × 1864 built-in
panel. Requires macOS 15 or later. The private display API can change.

This preview is ad hoc signed and has not been notarized. macOS may
block it. Keep Gatekeeper enabled. Source and local build instructions
are at https://github.com/praxstack/ScreenSalvage-cx

CX stays idle when the other ScreenSalvage desktop is in use.
Keep your working desktop in place until you are ready to switch.
After upgrading, verify and save your layout again to enable resume.

1. Save your work. Copy both apps to Applications in your home folder.
   Open ScreenSalvage CX. Keep Stop ScreenSalvage CX within reach.
2. Set your damaged edges and choose Preview area. Check the whole
   mint outline. Press Control + Option + Command + S to test Stop.
3. Grant Screen Recording through macOS if you choose. Reopen the app
   if prompted. Only the new virtual desktop is streamed locally.
4. Choose Start trial. Click Keep only if all four edges are visible
   and controls work. Otherwise wait for the 30-second rollback or
   press Control + Option + Command + S.

Optional login standby

Copy login-cx.sh to your home folder and quit CX. In Terminal run
    bash ~/login-cx.sh enable
After Keep, choose Save verified profile & resume in the menu bar to
opt in. Each resume requires Keep again. Stop clears automatic resume.
To turn off login standby, run
    bash ~/login-cx.sh disable

A physical repair is still the only way to fix panel damage.
