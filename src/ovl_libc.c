// memcpy et memset du module charge a la demande (version 1 Mo, src/souter_ovl.h : sans la bibliotheque d'AGT)
typedef unsigned long size_t;

void *memcpy(void *d, const void *s, size_t n)
{
	unsigned char *p = d;
	const unsigned char *q = s;
	if (!(((unsigned long)p | (unsigned long)q | n) & 3))
	{
		unsigned long *pl = (unsigned long *)p;
		const unsigned long *ql = (const unsigned long *)q;
		for (n >>= 2; n; n--)
			*pl++ = *ql++;
		return d;
	}
	while (n--)
		*p++ = *q++;
	return d;
}

void *memset(void *d, int c, size_t n)
{
	unsigned char *p = d;
	if (!(((unsigned long)p | n) & 3))
	{
		unsigned long v = (unsigned char)c;
		unsigned long *pl = (unsigned long *)p;
		v |= v << 8;
		v |= v << 16;
		for (n >>= 2; n; n--)
			*pl++ = v;
		return d;
	}
	while (n--)
		*p++ = (unsigned char)c;
	return d;
}
