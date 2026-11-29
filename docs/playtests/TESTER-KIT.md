# Come Up: playtest kit

Thanks for testing. Play for about three hours, ideally in one or two sittings. Don't look things up:
what confuses you is exactly what we want to hear.

## Starting
- Linux: run `come-up-<version>.x86_64`. Windows: run `come-up-<version>.exe`.
- Solo: start it and pick Continue or New game. Host co-op and Join co-op are on the title menu too.
- Co-op (up to 4): one player starts with `-- --host`, the others with `-- --join=<host's IP address>`
  (the host must let UDP port 24570 through their firewall or router).
- A second game beside your first: add `-- --save=user://second.json`.

## Controls
| Key | What it does |
|---|---|
| WASD, mouse | Move, look |
| Shift / Alt / Space | Sprint / walk / jump (handbrake in a car) |
| Q | Car radio: next station or off |
| E | Get in or out of a car; pick a lock (E again when the marker is in the window) |
| F | Do what the place offers: sell, pay, take a job, strip a car, buy, deal, crack the van |
| G | The place's second offer: haggle, buy from the fixer, next item at the gun dealer or the bench |
| C / H | Crew: who the fixer knows / sign them on (at the fixer); elsewhere H picks a worker and C gives them the next order (one is "come on the next heist") |
| H at the flat | Start a cook |
| 1-6, wheel, left / right mouse, R | Pick a weapon, fire, aim, reload |
| Tab | Phone: your messages, the fixer's job, Ruth's and Kovac's missions once they call, and each heist's state |
| F8 | Graphics quality: LOW, MEDIUM, HIGH |
| Controller | Left stick moves, triggers aim and fire, A jump, X act (F), B second (G), Y get in or out (E), shoulders weapons, d-pad reload / radio / crew / hire, Back phone, Start menu. Looking with the right stick isn't in yet: use the mouse |
| Esc | Menu: settings (mouse, volume, music, fullscreen, graphics), save and quit |

## What to try
You start with a stolen car's worth of nothing and a loan shark's debt. Steal cars, strip them, sell
the parts. Then there's the fixer's jobs, a printer for fake cash, a garage, crew, a car wash to clean
your money, a flat to grow and cook in, a gun dealer, a corner shop to hold up, a jeweller to smash and grab, a warehouse whose shipment truck waits in the yard at night, a club's counting room, a bank, and an armoured van
that drives around town. Ruth and Kovac call your phone (Tab) with work once you've rented the flat or bought a
gun; after the warehouse job, Dorn at the docks has crates to run to a drop against the clock. Suburban houses can be burgled by night (F at a front door, 22:00-05:00). Street races (STREET RACE mark on the main road) pay twice the stake under the time. A chop shop at the docks buys stolen cars whole, old VIN and all. Later the city's districts can be taken from two rival crews (shake down their fronts, sell on their
streets), run by your lieutenants, and City Hall can be bought. The police notice when you're seen.

## After playing
Send us:
1. Your session log: the newest file in
   - Linux: `~/.local/share/godot/app_userdata/Come Up/sessions/`
   - Windows: `%APPDATA%\Godot\app_userdata\Come Up\sessions\`
   It holds what you did in the game and when, nothing else. It never leaves your machine unless you send it.
2. Answers to these, as short as you like:
   - When were you bored? When were you confused?
   - What did you want to do and couldn't?
   - What was the best moment? The worst?
   - Would you play again tomorrow? Why or why not?
