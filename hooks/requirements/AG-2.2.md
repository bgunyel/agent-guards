### AG-2.2
- text: The `GH-` family is closed. REQUIREMENTS_GH_CLOSED in the driver
  holds every `GH-` entry `requirements/` held at cefc231, 197 of them, the
  legacy set among them, and this file holds it to that count and checksum;
  every `GH-` file under `requirements/` is in it, and every ID in it has its
  file. A `GH-` ID declared outside it is refused by the generator, which
  writes nothing, and named by `generated_bad`; one inside it is generated as
  before, so an entry that stays can still be edited. A literal opened and
  never closed is refused by the generator.
- from: AG-2
- kind: defect-permitting
- status: active
- direction: static: it reads the driver's literal, and drives the generator
  and `generated_bad` against fixtures
- note: A check-hooks.sh with no closed literal at all is read by the
  generator as having no closed set, because the generator fixtures written
  before AG-2 hold only the legacy literal; deleting it from the driver is
  caught here, by the count, and not by the generator.
- generated: checks/AG-2.sh
