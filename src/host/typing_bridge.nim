## The page to type a text on, in the place of the original's.
##
## The port's pages do not come through here, but a saved game can be in the middle of one of the
## original's that asks for a name.

import ../io/texts
import ../mode/typing
import ../original_saves/[guest_memory, layout, live_game]
import ../ui/display
import computer, processor, stand_ins

const typingAt* = 0x1482C'u32 ## title, prompt, most letters, and on the stack what is there

proc showTyping*(computer: Computer; display: Display) =
  ## Take over the typing of texts. Whether it was given up is noted with the key.
  computer.standInFor(typingAt, stackArguments = 1, standIn = proc (computer: Computer;
                                                                   registers: Registers): int32 =
    let memory = computer.memory
    let given = memory.read(computer.processor[esp] + 4, Address)
    let request = TextRequest(title: memory.readText(registers[eax]).decode,
                              prompt: memory.readText(registers[edx]).decode,
                              mostLetters: int(registers[ebx] and 0xFF),
                              text: memory.readText(given).decode)
    let text = display.letType(request, memory.readGame)
    memory.writeBytes(messagePlace, text.encode & "\0")
    int32(messagePlace))
