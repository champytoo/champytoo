// Pre-analysis: BSS block, Watcom register calling convention, entry point, relocated code pointers.
// Arguments: <relocs file> <entry hex> <code end hex> <bss start hex> <bss size hex>
import ghidra.app.script.GhidraScript;
import ghidra.program.database.SpecExtension;
import ghidra.program.model.address.*;
import ghidra.program.model.mem.*;
import java.nio.file.*;

public class PrepareImage extends GhidraScript {
    static final String WATCALL =
        "<prototype name=\"__watcall\" extrapop=\"unknown\" stackshift=\"4\">" +
        "<input>" +
        "<pentry minsize=\"1\" maxsize=\"4\"><register name=\"EAX\"/></pentry>" +
        "<pentry minsize=\"1\" maxsize=\"4\"><register name=\"EDX\"/></pentry>" +
        "<pentry minsize=\"1\" maxsize=\"4\"><register name=\"EBX\"/></pentry>" +
        "<pentry minsize=\"1\" maxsize=\"4\"><register name=\"ECX\"/></pentry>" +
        "<pentry minsize=\"1\" maxsize=\"500\" align=\"4\"><addr offset=\"4\" space=\"stack\"/></pentry>" +
        "</input>" +
        "<output killedbycall=\"true\">" +
        "<pentry minsize=\"4\" maxsize=\"10\" metatype=\"float\" extension=\"float\"><register name=\"ST0\"/></pentry>" +
        "<pentry minsize=\"1\" maxsize=\"4\"><register name=\"EAX\"/></pentry>" +
        "<pentry minsize=\"5\" maxsize=\"8\"><addr space=\"join\" piece1=\"EDX\" piece2=\"EAX\"/></pentry>" +
        "</output>" +
        "<unaffected>" +
        "<varnode space=\"ram\" offset=\"0\" size=\"4\"/>" +
        "<register name=\"ESP\"/><register name=\"EBP\"/><register name=\"ESI\"/><register name=\"EDI\"/>" +
        "<register name=\"EBX\"/><register name=\"ECX\"/><register name=\"EDX\"/><register name=\"DF\"/>" +
        "</unaffected>" +
        "<killedbycall><register name=\"EAX\"/></killedbycall>" +
        "</prototype>";

    @Override
    public void run() throws Exception {
        String[] args = getScriptArgs();
        long entry = Long.parseLong(args[1], 16), codeEnd = Long.parseLong(args[2], 16);
        long bss = Long.parseLong(args[3], 16), bssSize = Long.parseLong(args[4], 16);
        Memory memory = currentProgram.getMemory();
        MemoryBlock image = memory.getBlock(toAddr(0x10000));
        memory.split(image, toAddr(0xe0000));
        image.setName("code");
        image.setPermissions(true, false, true);
        MemoryBlock data = memory.getBlock(toAddr(0xe0000));
        data.setName("data");
        data.setPermissions(true, true, false);
        memory.createUninitializedBlock("bss", toAddr(bss), bssSize, false).setPermissions(true, true, false);

        new SpecExtension(currentProgram).addReplaceCompilerSpecExtension(WATCALL, monitor);
        currentProgram.getOptions("Decompiler").setString("Prototype Evaluation", "__watcall");

        addEntryPoint(toAddr(entry));
        createFunction(toAddr(entry), "_cstart_");
        int pointers = 0;
        for (String line : Files.readAllLines(Paths.get(args[0]))) {
            String[] f = line.split(" ");
            long site = Long.parseLong(f[0], 16), target = Long.parseLong(f[1], 16);
            if (site >= 0xe0000 && target < codeEnd) {      // data -> code: a function pointer
                disassemble(toAddr(target));
                createFunction(toAddr(target), null);
                pointers++;
            }
        }
        println("PREPARED code pointers in data: " + pointers);
    }
}
