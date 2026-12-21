module compiler.routine;

import pegged.grammar;

import std.conv, std.algorithm.searching, std.algorithm.iteration,
    std.algorithm.mutation, std.array, std.uni;
import compiler.compiler, compiler.variable, compiler.type, compiler.helper;
import language.expression, language.accessor;
import globals : target;

/** A routine (or function) */
class Routine
{
    /** The keyword that was used: SUB or FUNCTION */
    protected string keyword;
    /** Identifier */
    protected string name;
    /** Arguments */
    protected Variable[] arguments;
    /** Argument types */
    protected Type[] argTypes;
    /** variable holding the return value of the function */
    public Variable returnValue;
    /** Shared routines are visible outside the source file where they're defined */
    protected bool isShared = false;
    /** Private applies to methods, meaning it can only be called within the same type */
    protected bool isPrivate = false;
    /** Identifier of the file where the routine was defined */
    protected string fileId = "";
    /** Whether the routine is static or dynamic */
    protected bool isStatic = false;
    /** Is it inside a TYPE definition and thus being the method of a type? */
    protected bool isMethod = false;
    /** The size of stack frame that must be allocated upon calling the routine */
    protected int stackFrameSize = 0;
    /** A reference to the compiler object */
    protected Compiler compiler;
    /** The return type, VOID if it's a SUB */
    public Type type;
    /** To which Type the method belongs to */
    public Type parentType;
    /** Flag indicating whether the routine ever called itself */
    public bool recursed = false;
    /** Flag indicating whether the routine is defined (true) or declared only (false) */
    public bool isDefined = false;
    /** If false, the hashing routines will not use argument's as they're not added yet */
    public bool isDeclarationComplete = false;
    /** Inline function */
    protected bool isInline = false;
    /** Flag indicating that the routine was declared as FAST */
    protected bool isFast = false;

    /** Class constructor */
    this(string name, bool isShared, string fileId, Compiler compiler, string keyword,
            bool isStatic = false, bool isMethod = false, bool isPrivate = false,
            bool isInline = false, bool isFast = false)
    {
        this.name = toLower(name);
        this.isShared = isMethod || isShared;
        this.fileId = fileId;
        this.isStatic = isStatic;
        this.compiler = compiler;
        this.keyword = keyword;
        this.isMethod = isMethod;
        if (isMethod)
        {
            this.parentType = compiler.currentTypeDef;
        }
        this.isPrivate = isPrivate;
        this.isInline = isInline;
        this.isFast = isFast;
    }

    /** The assembly label of the entry point of this routine */
    public string getLabel()
    {
        return "F_" ~ (this.isShared
                ? "" : (compiler.currentFileId ~ ".")) ~ fixSymbol(this.name) ~ (
                this.argTypes.length > 0 ? "_" ~ getArgsHash() : "");
    }

    /** Add an argument to the routine's argument list */
    public void addArgument(Variable var)
    {
        this.arguments ~= var;
    }

    /** Add an argument type to the routine's argument type list */
    public void addArgType(Type type)
    {
        this.argTypes ~= type;
    }

    /** Add dynamic variable. Currently only cares about stack frame offset */
    public void addDynamicVariable(Variable var)
    {
        var.offsetWithinFrame = this.stackFrameSize;
        this.compiler.getImCode().appendProgramSegment(
                var.getAsmLabel() ~ " EQU " ~ to!string(var.offsetWithinFrame) ~ "\n");
        this.increaseStackFrameSize(var.getLength());
    }

    /** How many bytes must be allocated on stack for this routine */
    public int getStackFrameSize()
    {
        return this.stackFrameSize;
    }

    protected void increaseStackFrameSize(int incSize)
    {
        this.stackFrameSize += incSize;
        if (this.stackFrameSize > 128)
        {
            compiler.displayError("Maximum stack frame size of function exceeded");
        }
    }

    private string[] getArgTypeNames()
    {
        return argTypes.map!(argType => argType.name).array();
    }

    /** Returns the identifier of this variant among multiple implementations */
    public string getArgsHash()
    {
        return this.getArgTypeNames().join("_");
    }

    /** Returns the identifier of the function without its overloaded variants */
    public string getFunctionHash()
    {
        return [
            (isShared && !isMethod ? "" : fileId), keyword, name, type.name, (isMethod
                    ? parentType.name : "."),
            (isStatic ? "S" : "."), (isPrivate ? "P" : "."), (isShared
                    ? "H" : "."), (isMethod ? "M" : ".")
        ].join("|");
    }

    /** Returns a unique hash that identifies this routine */
    public string getHash()
    {
        return getFunctionHash() ~ "|" ~ getArgsHash();
    }

    /** Returns routine name with argument types in parenthesis */
    public string getNameWithArgTypes()
    {
        return this.name ~ "(" ~ this.getArgTypeNames().join(", ") ~ ")";
    }

    /** Getter for isStatic */
    public bool getIsStatic()
    {
        return isStatic;
    }

    /** Getter for isFast */
    public bool getIsFast()
    {
        return isFast;
    }

    /** Getter for isMethod */
    public bool getIsMethod()
    {
        return isMethod;
    }

    /** Getter for name */
    public string getName()
    {
        return name;
    }

    /** Getter for keyword */
    public string getKeyword()
    {
        return keyword;
    }

    /** Getter for arguments */
    public Variable[] getArguments()
    {
        return this.arguments;
    }
}

/** Container class for routies */
class RoutineCollection
{
    private Compiler compiler;
    private Routine[] routines;

    /** Class constructor */
    this(Compiler compiler)
    {
        this.compiler = compiler;
    }

    /** Find a routine by name and arg hash */
    public Routine get(string name, string argHash)
    {
        Routine[] r = find!(routine => routine.name == toLower(name) && (routine.isShared
                || routine.fileId == compiler.currentFileId) && routine.getArgsHash() == argHash)(
                routines);
        if (r.length > 0)
        {
            return r[0];
        }
        return null;
    }

    /** Find all variants of a routine by name */
    public Routine[] getVariants(string name)
    {
        return routines.filter!(routine => routine.name == toLower(name)
                && (routine.isShared || routine.fileId == compiler.currentFileId)).array;
    }

    /** Check if routine exists by name */
    public bool exists(string name)
    {
        return this.getVariants(name).length > 0;
    }

    /** Add a routine to the collection */
    public void add(Routine routine)
    {
        this.routines ~= routine;
    }

    public void postCheck()
    {
        foreach (Routine key; routines)
        {
            if (!key.isInline && !key.isDefined)
            {
                compiler.displayError(key.keyword ~ " " ~ key.getNameWithArgTypes()
                        ~ " declared but never defined");
            }
        }
    }
}

/** Parses and compiles a routine call in AST */
class RoutineCall : AccessorInterface
{
    // XCBASIC.Accessor
    protected ParseTree node;
    protected Routine[] candidates;
    protected Routine routine;
    protected Compiler compiler;
    protected string routineName;
    protected Variable thisVar;

    /** Class constructor */
    this(ParseTree node, Compiler compiler, bool failIfNotFound = true)
    {
        this.node = node;
        this.compiler = compiler;
        this.findCandidates();
        if (failIfNotFound && (candidates.length == 0))
        {
            AccessorException e = new AccessorException(
                    "SUB or FUNCTION \"" ~ routineName ~ "\" not found");
            e.isFatal = false;
            throw e;
        }
        this.findRoutine();
        if (failIfNotFound && (routine is null))
        {
            string[] typeNames;
            foreach (ref t; getCallerArgTypes())
            {
                typeNames ~= t.name;
            }
            string argTypesEnum = typeNames.join(", ");
            AccessorException e = new AccessorException(
                    "SUB or FUNCTION \"" ~ routineName
                    ~ "\" not callable using argument(s) (" ~ argTypesEnum ~ ")");
            e.isFatal = true;
            throw e;
        }
    }

    /** Is it a constant expression */
    public bool isConstant()
    {
        return false;
    }

    /** Returns the value if it's a constant */
    public float getConstVal()
    {
        return 0.0;
    }

    /** Get the type of the expression */
    public Type getType()
    {
        return routine.type;
    }

    protected ParseTree getExprList()
    {
        return node.children[$ - 1];
    }

    private Expression[] getCallerArgs()
    {
        Expression[] args;
        getExprList().children.each!((expr) {
            args ~= new Expression(expr, compiler);
        });
        return args;
    }

    private Type[] getCallerArgTypes()
    {
        return getCallerArgs().map!(e => e.getType()).array();
    }

    /**
     * Returns the penalty of passing the argument to a parameter
     * of the given type or int.max if it can't be passed
     */
    private int getArgPenalty(Expression arg, Type calleeType)
    {
        Type callerType = arg.getType();
        if (arg.isUntypedConstant() && arg.getConstValue().isInteger())
        {
            // Untyped integer constants fit any numeric type that can hold their value
            if (calleeType.isIntegral())
            {
                return calleeType.canHold(arg.getConstValue()) ? 0 : int.max;
            }
            if (calleeType.name == Type.FLOAT)
            {
                return callerType.getConversionPenalty(calleeType);
            }
            return int.max;
        }
        if (!callerType.isConvertable(calleeType))
        {
            return int.max;
        }
        return callerType.getConversionPenalty(calleeType);
    }

    protected string getCallerArgHash()
    {
        return getCallerArgTypes().map!(type => type.name).array().join("_");
    }

    protected string getPushArgs()
    {
        string asmCode = "";
        ParseTree exprList = getExprList();
        if (exprList.children.length != routine.argTypes.length)
        {
            compiler.displayError("Wrong number of arguments");
        }
        int argNo = 0;
        Variable arg;
        Type argType;
        foreach (ref expr; exprList.children)
        {
            Expression e = new Expression(expr, compiler);
            argType = routine.argTypes[argNo];
            e.setExpectedType(argType);
            e.eval();
            asmCode ~= to!string(e);
            if (routine.isStatic && !routine.isInline)
            {
                arg = routine.arguments[argNo];
                const string argTypeName = arg.type.isPrimitive ? arg.type.name : "udt";
                asmCode ~= "    pl" ~ argTypeName ~ "var " ~ arg.getAsmLabel();
                if (arg.type.name == Type.STRING)
                {
                    asmCode ~= ", " ~ to!string(arg.strLen);
                }
                else if (!arg.type.isPrimitive)
                {
                    asmCode ~= ", " ~ to!string(arg.type.length);
                }
                asmCode ~= "\n";
            }
            argNo++;
        }

        if (!routine.isStatic && !routine.isInline)
        {
            asmCode ~= "    framealloc " ~ to!string(routine.getStackFrameSize()) ~ "\n";
            for (argNo -= 1; argNo >= 0; argNo--)
            {
                arg = routine.arguments[argNo];
                const string argTypeName = arg.type.isPrimitive ? arg.type.name : "udt";
                asmCode ~= "    pldyn" ~ argTypeName ~ "var " ~ arg.getAsmLabel();
                if (arg.type.name == Type.STRING)
                {
                    asmCode ~= ", " ~ to!string(arg.strLen);
                }
                else if (!arg.type.isPrimitive)
                {
                    asmCode ~= ", " ~ to!string(arg.type.length);
                }
                asmCode ~= "\n";
            }
        }
        return asmCode;
    }

    protected string getExecCode()
    {
        string asmCode;
        if (!routine.isInline)
        {
            asmCode = "    import I_" ~ routine.getLabel() ~ "\n";
            asmCode ~= "    jsr " ~ routine.getLabel() ~ "\n";
            if (!routine.isStatic)
            {
                asmCode ~= "    framefree " ~ to!string(routine.getStackFrameSize()) ~ "\n";
            }
        }
        else
        {
            asmCode ~= "    " ~ routine.getLabel() ~ "\n";
        }
        return asmCode;
    }

    protected string getPullCode()
    {
        if (routine.type.name != Type.VOID && !routine.isInline)
        {
            const string returnTypeName = routine.type.isPrimitive ? routine.type.name : "udt";
            const string length = routine.type.isPrimitive
                ? "" : (", " ~ to!string(routine.type.length));
            return "    p" ~ returnTypeName ~ "var " ~ routine.returnValue.getAsmLabel()
                ~ length ~ "\n";
        }
        return "";
    }

    /** Returns intermediate code to call the routine and push its return value onto stack */
    public string getPushCode()
    {
        return getPushArgs() ~ getExecCode() ~ getPullCode();
    }

    public string getPushAddressCode()
    {
        return "    import I_" ~ routine.getLabel() ~ "\n" ~ "    pword " ~ routine.getLabel()
            ~ "\n";
    }

    protected void findCandidates()
    {
        routineName = node.children[0].matches.join("");
        // These functions depend on the KERNAL ROM
        if (target == "nes" && ["st", "pos", "csrlin"].canFind(routineName.toLower()))
        {
            compiler.displayError("Function " ~ routineName.toUpper() ~ " is not available for target nes");
        }
        candidates = compiler.getRoutines().getVariants(routineName);
    }

    protected void findRoutine()
    {
        import std.stdio;

        immutable string callerArgHash = getCallerArgHash();
        Expression[] callerArgs = getCallerArgs();
        int minIx = -1;
        int minVal = int.max;
        foreach (j, ref candidate; candidates)
        {
            if (candidate.argTypes.length != callerArgs.length)
            {
                continue;
            }
            if (candidate.getArgsHash() == callerArgHash)
            {
                // perfect match
                routine = candidate;
                return;
            }
            int score = 0;
            foreach (i, ref calleeType; candidate.argTypes)
            {
                immutable int penalty = getArgPenalty(callerArgs[i], calleeType);
                if (penalty == int.max)
                {
                    score = int.max;
                    break;
                }
                score += penalty;
            }
            if (score < minVal)
            {
                minVal = score;
                minIx = cast(int) j;
            }
        }
        if (minVal < int.max)
        {
            routine = candidates[minIx];
        }
    }

    /** Getter method for this.routine */
    public Routine getRoutine()
    {
        return this.routine;
    }

    /** Returns whether this is a sub, function or method call rather than a var access */
    public bool isFunctionCall() const
    {
        return true;
    }
}

/** Parses and compiles a method call in AST */
class MethodCall : RoutineCall
{
    private ushort thisOffset = 0;
    private bool callWithinSameType = false;
    private bool callToOtherType = false;

    /** Class constructor */
    this(ParseTree node, Compiler compiler, bool failIfNotFound = true)
    {
        super(node, compiler, failIfNotFound);
    }

    override protected void findCandidates()
    {
        // Not a method call if less than 2 members in dot notation
        if (count!((child) => child.name == "XCBASIC.Varname")(node.children) < 2)
        {
            return;
        }
        Type t;
        // Get method name
        immutable string methodName = node.children[$ - 2].matches.join("");
        // Get variable name
        immutable string varName = node.children[0].matches.join("");
        // Get type in which the method is called
        if (toLower(varName) == "this" && node.children.length == 2 /* && compiler.inTypeDef */ )
        {
            // THIS.method()
            t = compiler.currentTypeDef;
            callWithinSameType = true;
        }
        else if (toLower(varName) == "this")
        {
            // THIS.member...method()
            t = compiler.currentTypeDef;
            if (t is null)
            {
                compiler.displayError("The THIS keyword may only be used in a TYPE block");
            }
            callToOtherType = true;
        }
        else
        {
            thisVar = compiler.getVars().findVisible(varName);
            if (thisVar is null)
            {
                return;
            }
            t = thisVar.type;
        }

        string dotNotation = getDotNotation();

        this.thisOffset = t.getMemberOffset(dotNotation);
        immutable string methodFullName = t.getMemberType(dotNotation).name ~ "." ~ methodName;
        candidates = compiler.getRoutines().getVariants(methodFullName);
    }

    private string calculateThisAddress()
    {
        ParseTree varNode = node;
        varNode.children = varNode.children[0 .. $ - 2];
        VariableAccess access = new VariableAccess(varNode, compiler);
        return access.getPushAddressCode() ~ "    plwordvar TH\n";
    }

    private string getDotNotation()
    {
        string[] parts;
        node.children[1 .. $ - 2].each!((child) {
            if (child.name == "XCBASIC.Varname")
            {
                parts ~= child.matches.join("");
            }
        });
        return parts.join(".");
    }

    override protected void findRoutine()
    {
        super.findRoutine();
        if (this.routine !is null)
        {
            if (this.routine.isPrivate && compiler.currentTypeDef != this.routine.parentType)
            {
                immutable string methodName = node.children[$ - 2].matches.join("");
                compiler.displayError(
                        "PRIVATE method \"" ~ methodName ~ "\" not visible in this scope");
            }
        }

    }

    private string getSetThis()
    {
        assert(thisVar !is null, "Bad things going on here");
        string th = thisOffset > 0 ? "(" ~ thisVar.getAsmLabel() ~ " + " ~ to!string(
                thisOffset) ~ ")" : thisVar.getAsmLabel();
        return (compiler.inTypeDef ? "    pthis\n" : "") ~ calculateThisAddress();
    }

    private string getOffsetThis()
    {
        return "    pthis\n    offsetthis " ~ to!string(thisOffset) ~ "\n";
    }

    private string getRestoreThis()
    {
        return !compiler.inTypeDef ? "" : "    plthis\n";
    }

    /** Returns intermediate code to call the routine and push its return value onto stack */
    override public string getPushCode()
    {
        return getPushArgs() ~ (callWithinSameType ? "" : (callToOtherType
                ? getOffsetThis() : getSetThis())) ~ getExecCode() ~ (callWithinSameType
                ? "" : getRestoreThis()) ~ getPullCode();
    }
}
