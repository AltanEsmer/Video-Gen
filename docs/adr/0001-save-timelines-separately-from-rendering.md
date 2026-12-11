# Save timelines separately from rendering

Astra 6.3 authors a JSON timeline for each cut, and a shared local renderer produces the MP4 from that timeline. A model could generate a new render script for every cut, which would give it more freedom over each animation. A stable timeline gives this project repeatable local renders, editable timing, and a common renderer for future model comparisons. New motions require a change to the shared renderer.
