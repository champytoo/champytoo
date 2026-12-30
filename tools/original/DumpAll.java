// Post-analysis: every function's address, size, callers and callees, and its decompiled C.
// Arguments: <output directory>
import ghidra.app.decompiler.*;
import ghidra.app.script.GhidraScript;
import ghidra.program.database.SpecExtension;
import ghidra.program.model.data.VoidDataType;
import ghidra.program.model.listing.*;
import ghidra.program.model.scalar.Scalar;
import ghidra.program.model.symbol.SourceType;
import java.io.*;
import java.util.*;

public class DumpAll extends GhidraScript {
    // Compiler helpers that preserve every register: the stack check (size pushed, popped by it) and __GETDS.
    static final String[] SILENT = {"000be238", "000bdf30"};
    static final String PRESERVE =
        "<prototype name=\"__preserve\" extrapop=\"unknown\" stackshift=\"4\">" +
        "<input><pentry minsize=\"1\" maxsize=\"500\" align=\"4\"><addr offset=\"4\" space=\"stack\"/></pentry></input>" +
        "<output><pentry minsize=\"1\" maxsize=\"4\"><register name=\"EAX\"/></pentry></output>" +
        "<unaffected><register name=\"EAX\"/><register name=\"EBX\"/><register name=\"ECX\"/><register name=\"EDX\"/>" +
        "<register name=\"ESP\"/><register name=\"EBP\"/><register name=\"ESI\"/><register name=\"EDI\"/>" +
        "<register name=\"DF\"/></unaffected></prototype>";

    // `ret N`: how many argument bytes the function removes. Without it the decompiler loses ESP at each call.
    void setPurge(Function f) {
        for (Instruction i : currentProgram.getListing().getInstructions(f.getBody(), true))
            if (i.getMnemonicString().startsWith("RET")) {
                Object[] operands = i.getOpObjects(0);
                f.setStackPurgeSize(operands.length == 1 && operands[0] instanceof Scalar
                    ? (int) ((Scalar) operands[0]).getUnsignedValue() : 0);
                return;
            }
        f.setStackPurgeSize(0);
    }

    @Override
    public void run() throws Exception {
        File out = new File(getScriptArgs()[0]);
        out.mkdirs();
        for (Function f : currentProgram.getFunctionManager().getFunctions(true))
            if (f.getCallingConventionName().equals("unknown") || f.getCallingConventionName().equals("default"))
                f.setCallingConvention("__watcall");
        for (Function f : currentProgram.getFunctionManager().getFunctions(true)) setPurge(f);
        new SpecExtension(currentProgram).addReplaceCompilerSpecExtension(PRESERVE, monitor);
        for (String address : SILENT) {
            Function f = getFunctionAt(currentProgram.getAddressFactory().getAddress(address));
            f.setCallingConvention("__preserve");
            f.setReturnType(VoidDataType.dataType, SourceType.USER_DEFINED);
            f.setNoReturn(false);
        }
        DecompInterface decompiler = new DecompInterface();
        DecompileOptions options = new DecompileOptions();
        options.grabFromProgram(currentProgram);
        decompiler.setOptions(options);
        decompiler.openProgram(currentProgram);
        int ok = 0, failed = 0;
        try (PrintWriter index = new PrintWriter(new File(out, "functions.tsv"));
             PrintWriter code = new PrintWriter(new File(out, "all.c"))) {
            for (Function f : currentProgram.getFunctionManager().getFunctions(true)) {
                StringBuilder calls = new StringBuilder();
                for (Function g : f.getCalledFunctions(monitor)) calls.append(g.getEntryPoint()).append(' ');
                DecompileResults r = decompiler.decompileFunction(f, 120, monitor);
                boolean good = r != null && r.decompileCompleted();
                if (good) ok++; else failed++;
                index.println(f.getEntryPoint() + "\t" + f.getName() + "\t" + f.getBody().getNumAddresses() + "\t"
                    + f.getCallingFunctions(monitor).size() + "\t" + (good ? "ok" : "FAILED") + "\t" + calls.toString().trim());
                code.println("// ==== " + f.getEntryPoint() + " " + f.getName() + " size " + f.getBody().getNumAddresses());
                if (good) code.println(r.getDecompiledFunction().getC());
            }
        }
        println("DUMPED ok " + ok + " failed " + failed);
    }
}
