module statement.option_stmt;

import globals;
import pegged.grammar;
import std.array, std.algorithm.searching, std.string;
import compiler.compiler, language.statement, compiler.number;

class Option_stmt : Statement
{
    /** Class constructor */
    this(ParseTree node, Compiler compiler)
    {
        super(node, compiler);
    }

    /** Compiles the statement */
    void process()
    {
        if (compiler.getStatementsBegan())
        {
            compiler.displayError(
                    "You must place the OPTION directive before any other statements.");
        }
        ParseTree stmt = node.children[0];
        ParseTree opt = stmt.children[0];
        immutable string optionName = opt.matches.join().toUpper;
        Number numVal;
        string optionValueString;
        if (stmt.children.length > 1)
        {
            if (stmt.children[1].name == "XCBASIC.Number")
            {
                numVal = new Number(stmt.children[1], compiler);
            }
            else
            {
                optionValueString = stmt.children[1].matches[1 .. $ - 1].join().toLower;
            }
        }
        switch (optionName)
        {
        case "TARGET":
            compiler.displayError(
                    "OPTION TARGET is no longer supported. Use the --target command line option instead.");
            break;
        case "NOBASICLOADER":
            if (target == "nes")
            {
                compiler.displayWarning("OPTION NOBASICLOADER has no effect for the NES target");
            }
            basicLoader = false;
            break;
        case "STARTADDRESS":
            if (numVal is null || !numVal.type.isIntegral())
            {
                compiler.displayError("OPTION STARTADDRESS expects an integer number");
            }
            if (target == "nes")
            {
                compiler.displayWarning("OPTION STARTADDRESS is ignored for the NES target");
            }
            startAddress = numVal.intVal;
            break;
        case "INLINEDATA":
            inlineData = true;
            break;
        case "FASTINTERRUPT":
            fastIrqs = true;
            break;
        case "ASCII":
            asciiMode = true;
            break;
        case "SCROLLDIRECTION":
            if (target != "nes")
            {
                compiler.displayError("OPTION SCROLLDIRECTION is only available for target nes");
            }
            switch (optionValueString)
            {
            case "horizontal":
                nesVerticalScroll = false;
                break;
            case "vertical":
                nesVerticalScroll = true;
                break;
            default:
                compiler.displayError(
                        "OPTION SCROLLDIRECTION expects \"horizontal\" or \"vertical\"");
                break;
            }
            break;
        default:
            compiler.displayError("Unrecognized option: " ~ optionName);
            break;
        }

        setStartAddress();
    }
}
