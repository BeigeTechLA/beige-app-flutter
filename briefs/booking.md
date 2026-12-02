# Brief: book a shoot end to end

Read AGENT_BRIEF.md first: its tools, rules, login, payment and location notes,
and the final-report files all apply. Only the mission below changes — ignore
"explore the app" and spend your whole budget on booking one shoot.

Your job: starting from the home screen (you are logged in via the pre-filled
test account), go through the whole book-a-shoot flow and reach the payment
screen. Take a screenshot after every action and look at it before the next.

The flow has several steps and the exact wording may differ from this list —
follow what the app actually shows, not these names:

1. From home or the bottom "Book" tab, start a new shoot.
2. Pick a content type (photo / video / etc.).
3. Pick a shoot type.
4. Set WHEN and WHERE: choose a date and time, and a location. The date/time
   picker and the location/map are the two steps that break most — look hard at
   them on THIS device (cut labels, picker off-screen, map not loading, picked
   date not reflected on the next screen).
5. Fill the creative brief / shoot details. Try the shortest valid input, then
   on one pass try very long text to see if the field or the next screen breaks.
6. Pick crew / a creative / dream team (whatever the app offers). If it says "no
   creatives near you", set a Los Angeles location by hand (see AGENT_BRIEF.md)
   and continue. Only a true dead-end is a bug.
7. Any add-ons / editing options.
8. Review & confirm: check the summary — do the shoot type, date, location,
   crew and the TOTAL PRICE all match what you chose? A wrong or missing price
   here is a major finding.
9. Continue to payment. Reaching the payment screen is success. If a card is
   needed use the Stripe test card (AGENT_BRIEF.md). Do NOT complete a real
   charge: stop once you can see the payment sheet and confirm the amount.

At every step check the device-specific things from AGENT_BRIEF.md (cut text,
keyboard hiding buttons, dark-mode contrast, large text, tablet stretch) and
whether the Back button returns you to the right step with your choices kept.

Report as in AGENT_BRIEF.md: how far you got (which step you reached or where
you got stuck), issues most severe first, and the persona's /10.
